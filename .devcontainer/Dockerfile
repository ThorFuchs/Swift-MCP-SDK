# SPDX-License-Identifier: Apache-2.0
# Experimental Codespaces environment; not SDK dependency or release admission.
# Historical official Swift 6.4.2 Noble multi-architecture index, fixed for
# comparison with the existing isolated Linux experiments. Verify availability,
# platform manifest and runtime identity during provisioning.
FROM docker.io/library/swift@sha256:23d9b28ad97fb1cf1999edc3a0cb265ee915ed42299a9344e7173d5a6d2b05f4
USER root
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates curl python3 git openssh-server \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash sdkdev \
    && install -d -m 0755 /run/sshd \
    && /usr/sbin/sshd -t
USER sdkdev
