#!/usr/bin/env python3
"""Inactive review draft: run the exact public LNX01 witness on a native Linux runner."""
import ctypes, hashlib, json, os, pathlib, shutil, signal, subprocess, sys, time

SDK_SHA = 'b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e'
SDK_TREE = 'e0ec1ceaaa35c5d5c51924c62be00524aa19844e'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
MIN_FREE = 4 * 1024**3
START_FREE = 10 * 1024**3
KEY = '52BB7E3DE28A71BE22EC05FFEF80A866B47A981F'
if not __debug__: raise SystemExit('verification requires Python assertions')
root = pathlib.Path(os.environ['GITHUB_WORKSPACE'])
sdk, proposal = root / 'sdk', root / 'workflow-src/Docs/Release/Proposals'
temp = pathlib.Path(os.environ['RUNNER_TEMP']) / 'rc1-native-lnx01'
expected_arch = os.environ['RC1_EXPECTED_ARCH']
assert expected_arch in ('aarch64', 'x86_64')
for p in (root, pathlib.Path(os.environ['RUNNER_TEMP'])):
    assert p.stat().st_dev == pathlib.Path('/').stat().st_dev, f'unmonitored filesystem: {p}'

class DiskHold(RuntimeError): pass

def free(): return shutil.disk_usage('/').free

def check_free(limit=MIN_FREE):
    value = free(); print('free_bytes', value, 'floor_bytes', limit, flush=True)
    if value < limit: raise DiskHold('INFRASTRUCTURE_HOLD: disk floor')

def alive_group(pgid):
    try: os.killpg(pgid, 0); return True
    except ProcessLookupError: return False

def reap():
    while True:
        try:
            pid, _ = os.waitpid(-1, os.WNOHANG)
            if not pid: break
        except ChildProcessError: break

def direct_children():
    path = pathlib.Path(f'/proc/self/task/{os.getpid()}/children')
    return [int(value) for value in path.read_text().split()]

def stop_adopted():
    # The guard is a Linux child subreaper. Only its direct/adopted children are
    # signalled; pidfds avoid signalling an unrelated reused process ID.
    deadline = time.monotonic() + 10
    while True:
        reap(); children = direct_children()
        if not children: return
        sig = signal.SIGTERM if time.monotonic() < deadline else signal.SIGKILL
        for pid in children:
            try:
                fd = os.pidfd_open(pid, 0)
                try:
                    if pid in direct_children(): signal.pidfd_send_signal(fd, sig)
                finally: os.close(fd)
            except ProcessLookupError: pass
        if time.monotonic() > deadline + 10: raise RuntimeError('owned descendants did not join')
        time.sleep(.1)

def stop_group(p):
    if p.poll() is None:
        try: os.killpg(p.pid, signal.SIGTERM)
        except ProcessLookupError: pass
        deadline = time.monotonic() + 10
        while p.poll() is None and time.monotonic() < deadline: time.sleep(.2)
        if p.poll() is None:
            try: os.killpg(p.pid, signal.SIGKILL)
            except ProcessLookupError: pass
    p.wait()
    stop_adopted()

def run(args, *, env=None, ok=False, output=None):
    check_free()
    print('COMMAND', json.dumps([str(a) for a in args]), flush=True)
    p = subprocess.Popen([str(a) for a in args], env=env, stdout=output, start_new_session=True)
    try:
        while p.poll() is None:
            if free() < MIN_FREE:
                print('INFRASTRUCTURE_HOLD: disk guard triggered; stopping owned process group', flush=True)
                stop_group(p)
                print('COMMAND_TERMINATED_EXIT',p.returncode,flush=True)
                raise DiskHold('disk guard triggered')
            time.sleep(2)
        status = p.wait(); reap()
        if alive_group(p.pid) or direct_children():
            stop_group(p)
            raise RuntimeError('owned descendants outlived command')
        print('COMMAND_EXIT', status, flush=True)
        if status and not ok: raise subprocess.CalledProcessError(status, args)
        return status
    except BaseException:
        if p.poll() is None or direct_children(): stop_group(p)
        raise

def read(args): return subprocess.check_output([str(a) for a in args], text=True).strip()
def sha(path): return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()

# Cancellation is caught so the currently owned process group is terminated and joined.
def interrupted(signum, _frame): raise RuntimeError(f'runner received signal {signum}')
signal.signal(signal.SIGTERM, interrupted)
signal.signal(signal.SIGINT, interrupted)

# Reap descendants if a tool exits before its children, then join the owned group.
assert hasattr(os, 'pidfd_open') and hasattr(signal, 'pidfd_send_signal'), 'Linux pidfd support required'
libc = ctypes.CDLL(None, use_errno=True)
if libc.prctl(36, 1, 0, 0, 0) != 0: raise OSError(ctypes.get_errno(), 'PR_SET_CHILD_SUBREAPER')
assert os.uname().machine == expected_arch
assert pathlib.Path('/etc/os-release').read_text().find('VERSION_ID="24.04"') >= 0
assert read(['git','-C',sdk,'rev-parse','HEAD']) == SDK_SHA
assert read(['git','-C',sdk,'rev-parse','HEAD^{tree}']) == SDK_TREE
assert not read(['git','-C',sdk,'status','--porcelain'])
assert sha(sdk/'Package.resolved') == LOCK
check_free(START_FREE)
temp.mkdir(exist_ok=False)
print('HOST', read(['uname','-a']), 'IMAGE', os.environ.get('ImageOS'), os.environ.get('ImageVersion'), flush=True)
print('OS', pathlib.Path('/etc/os-release').read_text(), flush=True)
for name in ('git','curl','gpg','tar','python3','pkg-config'):
    path = shutil.which(name); assert path, f'missing prerequisite: {name}'
    print('TOOL',name,os.path.realpath(path),'sha256',sha(os.path.realpath(path)),flush=True)
run(['curl','--version'])
# Required SDKs and libraries are checked without modifying the hosted image.
for package in ('libcurl4-openssl-dev','libedit2','libgcc-13-dev','libsqlite3-0','libstdc++-13-dev','libxml2-dev','libz3-dev','zlib1g-dev'):
    run(['dpkg-query','-W','-f=${Status}\\n',package])
    assert read(['dpkg-query','-W','-f=${Status}',package]) == 'install ok installed', package

env = os.environ.copy(); env['HOME'] = str(temp); env['LC_ALL'] = 'C'
swift = shutil.which('swift')
version = read([swift,'--version']) if swift else ''
target = expected_arch + '-unknown-linux-gnu'
if 'Swift version 6.4.2 ' in version and ('Target: '+target) in version:
    print('TOOLCHAIN_SOURCE runner-image; binary signature not independently checked',flush=True)
else:
    # Use only the Swift 6.x release key with a pinned official fingerprint.
    archdir = 'ubuntu2404-aarch64' if expected_arch == 'aarch64' else 'ubuntu2404'
    suffix = '-aarch64' if expected_arch == 'aarch64' else ''
    filename = 'swift-6.4.2-RELEASE-ubuntu24.04' + suffix + '.tar.gz'
    base = 'https://download.swift.org/swift-6.4.2-release/' + archdir + '/swift-6.4.2-RELEASE/'
    archive, sig, keyfile = temp/filename, temp/(filename+'.sig'), temp/'swift-key.asc'
    for url, out in ((base+filename,archive),(base+filename+'.sig',sig),('https://swift.org/keys/release-key-swift-6.x.asc',keyfile)):
        run(['curl','--fail','--silent','--show-error','--location','--proto','=https','--tlsv1.2','--max-time','1800','--output',out,url],env=env)
    env['GNUPGHOME'] = str(temp/'gnupg'); pathlib.Path(env['GNUPGHOME']).mkdir(mode=0o700)
    key_listing = temp/'key-fingerprints.txt'
    with key_listing.open('w') as stream:
        run(['gpg','--batch','--with-colons','--show-keys',keyfile],env=env,output=stream)
    key_output = key_listing.read_text()
    assert any(line.split(':')[0] == 'fpr' and line.split(':')[9] == KEY for line in key_output.splitlines()), 'unexpected Swift key fingerprint'
    run(['gpg','--batch','--import',keyfile],env=env)
    statusfile = temp/'signature-status.txt'
    run(['gpg','--batch','--status-file',statusfile,'--verify',sig,archive],env=env)
    valid = [line.split() for line in statusfile.read_text().splitlines() if line.startswith('[GNUPG:] VALIDSIG ')]
    assert any(len(x) >= 12 and (x[2] == KEY or x[11] == KEY) for x in valid), 'signature signer mismatch'
    print('TOOLCHAIN_ARCHIVE',filename,'sha256',sha(archive),'signing_key',KEY,flush=True)
    before = free(); run(['tar','-xzf',archive,'-C',temp],env=env)
    print('TOOLCHAIN_EXTRACTION_BYTES',before-free(),flush=True)
    candidates = list(temp.glob('swift-6.4.2-RELEASE-ubuntu24.04*/usr/bin/swift'))
    assert len(candidates) == 1, 'unexpected toolchain archive layout'
    swift = str(candidates[0]); env['PATH'] = str(candidates[0].parent) + ':' + env['PATH']
    version = read([swift,'--version']); print('TOOLCHAIN_SOURCE official-signed-archive',flush=True)
assert 'Swift version 6.4.2 ' in version and ('Target: '+target) in version, version
print('SWIFT',version,'path',os.path.realpath(swift),'sha256',sha(os.path.realpath(swift)),flush=True)
print('NETWORK native runner; no network namespace isolation; only controlled synthetic test endpoint',flush=True)
scratch = temp/'scratch'
run([swift,'package','--package-path',sdk,'--scratch-path',scratch,'--disable-dependency-cache','--force-resolved-versions','resolve'],env=env)
run(['python3',proposal/'linux-hosted-audit.py',sdk,scratch],env=env)
try:
    status = run([swift,'test','--package-path',sdk,'--scratch-path',scratch,'--disable-automatic-resolution','--jobs','2','--no-parallel','--filter','nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals'],env=env,ok=True)
except BaseException:
    print('TEST_EXIT NOT_RECORDED; POST_RUN_AUDIT NOT_RUN',flush=True)
    raise
print('TEST_EXIT',status,flush=True)
try:
    run(['python3',proposal/'linux-hosted-audit.py',sdk,scratch],env=env)
    assert sha(sdk/'Package.resolved') == LOCK
    assert not read(['git','-C',sdk,'status','--porcelain'])
    print('POST_RUN_AUDIT PASS',flush=True)
except DiskHold as error:
    print('POST_RUN_AUDIT NOT_RUN',str(error),flush=True)
    if status: sys.exit(status)
    raise
except BaseException as error:
    print('POST_RUN_AUDIT FAILED',type(error).__name__,str(error),flush=True)
    if status: sys.exit(status)
    raise
sys.exit(status)
