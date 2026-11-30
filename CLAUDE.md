# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A sandboxed Claude Code Remote Control server, meant to run under **Docker Desktop on Windows 11**
(x86-64) so that sessions elsewhere can delegate tasks to it. Development happens on Linux with
Podman. `README.md` (German) is the operator guide: setup, daily use, maintenance, residual risks.

There is no application code, linter or test suite.

## Commands

```bash
podman compose config -q                       # syntax check for compose.yaml
podman build -t localhost/aisb-test-claude claude
podman build -t localhost/aisb-test-proxy proxy
```

Isolation smoke test with plain Podman, without a Claude login or a real token:

```bash
podman network create --internal aisb-test-sandbox
podman network create aisb-test-egress
H="--read-only --cap-drop=all --security-opt=no-new-privileges"
podman run -d --name aisb-test-proxy $H --tmpfs /tmp:mode=1777 \
  --network aisb-test-sandbox:alias=proxy --network aisb-test-egress localhost/aisb-test-proxy

# one probe; swap the command to check other things
podman run --rm $H --tmpfs /tmp:exec,mode=1777 --network aisb-test-sandbox \
  -e HTTPS_PROXY=http://proxy:3128 localhost/aisb-test-claude \
  curl -s -o /dev/null -w '%{http_connect}\n' https://example.com/

podman logs aisb-test-proxy
podman rm -f aisb-test-proxy && podman network rm aisb-test-sandbox aisb-test-egress
```

Expected: `200` as CONNECT status for allowlisted hosts; `403` for other hosts, raw IPs and ports
other than 443; no connection at all with `--noproxy '*'`. To test the git credential helper, mount a
dummy file at `/run/secrets/git_token` and run `git credential fill`.

This test bypasses `compose.yaml`, and Podman does not stand in for Docker's
`gateway_mode_ipv4: isolated`. Keep the "Teststand" section of the README accurate about what has
and has not been verified.

## Architecture

Two containers. `claude` sits only on the internal network `sandbox` and has no route out. `proxy`
(Squid) sits on `sandbox` and `egress` and is the single way to the internet: CONNECT only, port 443
only, hostnames from `proxy/allowlist.txt`, and no destinations resolving to private addresses.
No ports are published and no host directories are mounted. The only host input is the Docker secret
`secrets/git_token.txt` (not in git), which `claude/gitconfig` hands to git for `https://github.com`.

Isolation is the point of the project. Every allowlisted host is also a possible exfiltration path,
and any mount, capability or published port weakens the setup, so call out such trade-offs.

## Constraints that span files

- **Read-only root filesystem.** Only the volumes (`/home/dev/work`, `/home/dev/.claude`) and tmpfs
  mounts (`/tmp`, `/home/dev/.cache`) are writable. A new tool that writes elsewhere needs a cache
  environment variable or a mount in `compose.yaml`; toolchains go into `claude/Dockerfile`.
- **Updating Claude Code** means changing `CLAUDE_VERSION` and `CLAUDE_SHA256` together (checksum:
  `platforms["linux-x64"].checksum` in
  `https://downloads.claude.ai/claude-code-releases/<version>/manifest.json`). Auto-update is off.
  Do not go below 2.1.326: Remote Control needs it to work through a CONNECT-only proxy.
- **Remote Control** needs a claude.ai `/login`; API keys and `setup-token` tokens do not work.
  Setting `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` or `CLAUDE_CODE_DISABLE_FEATURE_FLAGS`
  disables it.
- **`claude/managed-settings.json`** governs the Claude inside the container: no bypass-permissions
  mode, no claude.ai connectors, no artifacts, approval for messages to other machines.
- Files are copied into Linux images, possibly from a Windows checkout: `.gitattributes` forces LF,
  and `COPY --chmod` keeps config files readable for the non-root users.
