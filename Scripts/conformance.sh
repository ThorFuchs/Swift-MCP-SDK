#!/bin/bash
# Canonical entrypoint for the pinned official MCP conformance referee.
set -euo pipefail
umask 077
root="$(cd "$(dirname "$0")/.." && pwd)"
node -e 'if (Number(process.versions.node.split(".")[0]) < 24) { console.error("Node.js 24+ required"); process.exit(1) }'
if [[ "$(uname -s)" == "Linux" ]]; then
    # Linux has explicit ownership supervision. Install the pinned referee
    # beforehand; the launcher never provisions or resolves npm dependencies.
    exec python3 -B "$root/Tools/Conformance/linux-supervisor.py" "$@"
fi
if [[ ! -x "$root/Tools/Conformance/node_modules/.bin/conformance" ]]; then
    (cd "$root/Tools/Conformance" && npm ci --ignore-scripts --no-audit --no-fund)
fi
exec node "$root/Tools/Conformance/run.mjs" "$@"
