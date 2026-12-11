#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Explicit, non-root, fixture-only native mount qualification. Never installs dependencies."""
import argparse
import array
import fcntl
import errno
import hashlib
import re
import json
import os
import pathlib
import shutil
import socket
import stat
import struct
import subprocess
import sys
import tempfile


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def validate_probe(path, expected_sha256):
    """Admit an operator-built, native 64-bit ELF, not a script or foreign binary.

    This is identity checking, not sandboxing or an executable trust decision.
    Only pass a digest of a binary built from the reviewed fixture source.
    """
    require(re.fullmatch(r'[0-9a-f]{64}', expected_sha256) is not None, 'invalid probe SHA-256')
    path = pathlib.Path(path)
    require(path.is_absolute() and not path.is_symlink(), 'probe path must be absolute, not a symlink')
    path = path.resolve(strict=True)
    st = path.stat()
    require(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid(), 'probe must be a caller-owned regular file')
    require(os.access(path, os.X_OK) and not st.st_mode & (stat.S_ISUID | stat.S_ISGID | 0o022),
            'probe must be executable, not set-ID or group/world writable')
    require(64 <= st.st_size <= 256 * 1024 * 1024, 'probe size outside admitted bounds')
    machine = {'x86_64': 62, 'aarch64': 183}.get(os.uname().machine)
    with path.open('rb') as binary:
        header = binary.read(64)
        require(header[:7] == b'\x7fELF\x02\x01\x01' and len(header) == 64,
                'probe must be little-endian ELF64')
        kind, arch, version = struct.unpack_from('<HHI', header, 16)
        require(machine is not None and arch == machine and kind in (2, 3) and version == 1,
                'probe ELF type/architecture mismatch')
        binary.seek(0)
        digest = hashlib.file_digest(binary, 'sha256').hexdigest()
    require(digest == expected_sha256, 'probe SHA-256 mismatch')
    return path


def mounted(path):
    # mkdtemp uses an ASCII path without spaces; do not touch unrelated mounts.
    return any(line.split()[4] == str(path) for line in pathlib.Path('/proc/self/mountinfo').read_text().splitlines())


def witness(path):
    root = pathlib.Path(path)
    require({'fixture', 'resources', 'tools'} <= set(os.listdir(root)), 'root listing')
    file = root / 'resources/foo/a/b'
    alias = root / 'fixture/resources/foo/a/b'
    require(file.read_bytes() == alias.read_bytes() == b'hello from MCPFS\n', 'resource bytes')
    require(file.stat().st_ino == alias.stat().st_ino, 'alias inode')
    tool = root / 'tools/echo'
    with tool.open('rb', buffering=0) as fh:
        require(fh.read() == b'fixture echo', 'metadata')
        payload = b'{"fixture":true}'
        frame = bytearray(struct.pack('<I', len(payload)) + payload + bytes(4092 - len(payload)))
        require(fcntl.ioctl(fh, 0x50004d70, frame, True) == 0, 'APPEND')
        require(fcntl.ioctl(fh, 0x00004d71, 0) == 1, 'RUN')
        result = bytearray(4096)
        require(fcntl.ioctl(fh, 0x90004d72, result, True) == 0, 'NEXT')
        n, = struct.unpack_from('<I', result)
        require(n == len(payload) and result[4:4+n] == payload, 'tool payload')
        result = bytearray(4096)
        require(fcntl.ioctl(fh, 0x90004d72, result, True) == 0 and result == bytes(4096), 'tool EOF')
        try:
            fcntl.ioctl(fh, 0x00004d71, 0)
        except OSError as exc:
            require(exc.errno == errno.EALREADY, 'duplicate RUN errno')
        else:
            raise RuntimeError('duplicate RUN accepted')
    print('FS02B_NATIVE_OPERATIONS_PASS', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--host-window-confirmed', action='store_true')
    parser.add_argument('--probe-binary', help='absolute path to reviewed, prebuilt native fixture')
    parser.add_argument('--probe-sha256', help='SHA-256 of that exact fixture binary')
    parser.add_argument('--witness', help=argparse.SUPPRESS)
    args = parser.parse_args()
    require(bool(args.probe_binary) == bool(args.probe_sha256), 'probe binary and SHA-256 must be supplied together')
    if args.witness:
        require(not args.probe_binary and not args.execute and not args.host_window_confirmed, 'invalid witness arguments')
        witness(args.witness)
        return 0
    package = pathlib.Path(__file__).resolve().parents[1]
    prebuilt = validate_probe(args.probe_binary, args.probe_sha256) if args.probe_binary else None
    helper = shutil.which('fusermount3')
    device = pathlib.Path('/dev/fuse')
    checks = {'linux': sys.platform == 'linux', 'non_root': os.geteuid() != 0,
              'fuse_device': device.exists() and stat.S_ISCHR(device.stat().st_mode),
              'device_access': os.access(device, os.R_OK | os.W_OK), 'fusermount3': bool(helper),
              'swift_or_prebuilt': prebuilt is not None or bool(shutil.which('swift')), 'architecture': os.uname().machine in ('x86_64', 'aarch64')}
    print(json.dumps(checks, sort_keys=True), flush=True)
    if prebuilt:
        print('FS02B_PREBUILT_SHA256 ' + args.probe_sha256, flush=True)
    if not all(checks.values()):
        print('FS02B_HOST_HOLD', flush=True)
        return 2
    if not args.execute:
        print('FS02B_PREFLIGHT_ONLY', flush=True)
        return 0
    require(args.host_window_confirmed, 'explicit host window required')
    if prebuilt:
        probe = validate_probe(prebuilt, args.probe_sha256)
    else:
        subprocess.run(['swift', 'build', '--package-path', str(package), '--jobs', '2', '--product', 'mcpfs-fuse-probe'], check=True, timeout=600)
        binpath = subprocess.check_output(['swift', 'build', '--package-path', str(package), '--show-bin-path'], timeout=30, text=True).strip()
        probe = pathlib.Path(binpath) / 'mcpfs-fuse-probe'
    root = pathlib.Path(tempfile.mkdtemp(prefix='mcpfs-fs02b-', dir='/tmp'))
    mountpoint = root / 'mnt'
    mountpoint.mkdir(mode=0o700)
    fd = None
    mount_proc = None
    server = None
    try:
        parent, child = socket.socketpair()
        with parent, child:
            parent.settimeout(15)
            env = dict(os.environ, _FUSE_COMMFD=str(child.fileno()))
            env.pop('_FUSE_COMMFD2', None)
            mount_proc = subprocess.Popen([helper, '-o', 'ro,nosuid,nodev,noexec,default_permissions,fsname=mcpfs-fs02b', '--', str(mountpoint)], env=env, pass_fds=(child.fileno(),))
            child.close()
            _, ancillary, flags, _ = parent.recvmsg(1, socket.CMSG_SPACE(4 * 4))
            descriptors = array.array('i')
            for level, kind, value in ancillary:
                if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
                    descriptors.frombytes(value[:len(value) - len(value) % descriptors.itemsize])
            if flags & socket.MSG_CTRUNC or len(descriptors) != 1:
                for received in descriptors:
                    os.close(received)
                raise RuntimeError('invalid mount descriptor receipt')
            fd = descriptors[0]
            require(mount_proc.wait(timeout=15) == 0, 'fusermount3 failed')
        require(mounted(mountpoint), 'mountinfo missing')
        if prebuilt:
            validate_probe(probe, args.probe_sha256)
        server = subprocess.Popen([str(probe), '--fuse-fd', str(fd)], pass_fds=(fd,), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        os.close(fd)
        fd = None
        subprocess.run([sys.executable, __file__, '--witness', str(mountpoint)], check=True, timeout=30)
        subprocess.run([helper, '-u', '--', str(mountpoint)], check=True, timeout=15)
        output, _ = server.communicate(timeout=15)
        print(output, end='', flush=True)
        require(server.returncode == 0 and 'FS02B_DESCRIPTOR_JOIN negotiated=true' in output and ' calls=1' in output, 'joined descriptor receipt')
        require(not mounted(mountpoint), 'mount remains')
        if prebuilt:
            validate_probe(probe, args.probe_sha256)
        print('FS02B_NATIVE_FIXTURE_PASS', flush=True)
        return 0
    finally:
        if fd is not None:
            os.close(fd)
        if mount_proc is not None and mount_proc.poll() is None:
            mount_proc.kill(); mount_proc.wait(timeout=5)
        try:
            if mounted(mountpoint):
                subprocess.run([helper, '-u', '--', str(mountpoint)], timeout=15, check=False)
        finally:
            if server is not None and server.poll() is None:
                server.terminate()
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill(); server.wait(timeout=5)
        if mounted(mountpoint):
            print('FS02B_CLEANUP_HOLD: ' + str(mountpoint), file=sys.stderr, flush=True)
        else:
            mountpoint.rmdir(); root.rmdir()


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print('FS02B_ERROR: ' + str(error), file=sys.stderr, flush=True)
        sys.exit(1)
