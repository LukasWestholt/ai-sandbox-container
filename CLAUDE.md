# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A setup script for a sandboxed, remotely controllable Claude Code session on **Windows 11** (x86-64),
built on Docker Sandboxes (`sbx`), so that sessions elsewhere can delegate tasks to it. Development
happens on Linux with Podman; neither `sbx` nor PowerShell is installed there. `README.md` (German)
is the operator guide: setup, daily use, maintenance, residual risks.

There is no build, linter or test suite.

## Testing

`setup.ps1` can be exercised in a PowerShell container with a stand-in `sbx` that records its
arguments. Put the stub outside the repo, in a directory given as `$STUB`:

```bash
cat > "$STUB/sbx" <<'EOF'
#!/bin/sh
echo "sbx $*" >&2
case "$1 $2" in
  "ls -q") echo "$FAKE_SANDBOXES" ;;
  "policy init") exit "${FAKE_INIT_RC:-0}" ;;
esac
EOF
chmod +x "$STUB/sbx"

podman run --rm -v "$PWD:/repo:ro,Z" -v "$STUB:/stub:ro,Z" mcr.microsoft.com/powershell:latest \
  pwsh -NoProfile -c '$env:PATH = "/stub:" + $env:PATH; /repo/setup.ps1 -Memory 24g'
```

`-e FAKE_SANDBOXES=winbox` takes the "already exists" path; `-e FAKE_INIT_RC=1` takes the
"preset already set" prompt.

This only checks control flow and argument passing. It says nothing about real `sbx` behaviour or
Windows PowerShell 5.1. Verify new `sbx` commands against
`https://docs.docker.com/reference/cli/sbx/` (append `.md` to a page for plain text), and keep the
"Teststand" section of the README accurate.

## Design

Isolation is enforced by the host side of `sbx`: a microVM per sandbox, a proxy that applies network
rules and injects the GitHub token and Claude login, and no mounted workspace. The agent has `sudo`
inside the VM, so nothing configured inside the sandbox counts as a safeguard.

Every allowed host is a possible exfiltration path, and any mount, published port or forwarded agent
weakens the setup, so call out such trade-offs.

## Constraints

- Allowlist entries need a port (`host:443`). A bare hostname opens every port, and with SSH agent
  forwarding that would allow pushing past the read-only token. Keep forwarding disabled as well.
- `allowlist.txt` is not the complete set of reachable hosts: the `sbx` Claude template adds its own
  rules. Blocking one of those needs `denylist.txt`, since deny wins over allow.
- `setup.ps1` creates everything only when the sandbox does not exist. Re-runs apply the two host
  lists and must not restart the daemon or overwrite the secret. Removing a line from a list does not
  remove the rule.
- `sbx settings set` changes are host-wide.
- Keep `setup.ps1` ASCII: Windows PowerShell 5.1 misreads UTF-8 without BOM.
- The Remote Control variant is interactive (`-- --remote-control`); server mode is less proven in
  `sbx`.
- The earlier Docker Compose and Squid setup is in commit `2fa69e2`.
