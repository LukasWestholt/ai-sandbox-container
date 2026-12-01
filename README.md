# ai-sandbox-container

Claude Code as a Remote-Control-reachable session on a Windows 11 machine, isolated with
[Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`).

```
claude.ai / laptop  <-->  api.anthropic.com  <--  sbx proxy on the host  <--  mini VM with Claude
                                                  (network rules, secrets)
```

- Each sandbox is its own VM with its own kernel.
- No folder from the Windows machine is mounted in.
- The GitHub token and Claude login stay on the host. The proxy injects them into requests.
- Everything outbound is blocked unless a rule allows it.

> **Not yet fully verified end-to-end on Windows.** See [Test Setup](#test-setup).

## Setup

Prerequisites: Windows 11 (x86-64), a Docker account, a claude.ai subscription. Docker Desktop is
not required.

**1. One-time, PowerShell as Administrator** (restart afterward if needed):

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -All
```

**2. Install `sbx`** (open a new, regular terminal afterward):

```powershell
winget install -h Docker.sbx
sbx login
```

**3. Create a GitHub token** (Settings > Developer settings > Fine-grained tokens): only the
repos you need, **Contents: Read-only** permission, with an expiration date.

**4. Set up the sandbox** (in this folder):

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Memory 24g
```

`-Memory` and `-Cpus` are optional. Without them you get all CPUs and half the RAM, at most
32 GB. `-Name` changes the sandbox name (default `winbox`).

**5. Start and log in:**

```powershell
sbx run --name winbox -- --remote-control winbox
```

Run `/login` in the session. If Remote Control isn't active afterward: `/remote-control`.

**6. Optional, after a successful login:** prevent the sandbox from opening links in the Windows
browser (applies to all sandboxes):

```powershell
sbx settings set browser.enabled false
```

## Usage

- Browser or phone: claude.ai/code, session `winbox`.
- From a laptop session: `/remote-control`, then `/list-agents`, then e.g. "Please ask winbox to
  clone `https://github.com/ORG/REPO`, run the tests, and report the result."
- Clone over HTTPS only. Pushing doesn't work with the read-only token; results come back as a
  diff or via `sbx cp winbox:/home/agent/workspace/REPO .`
- Leave the terminal with `sbx run` open and disable Windows standby.

Claude runs in the sandbox **without confirmation prompts** (`--dangerously-skip-permissions`,
`sbx`'s default). You will likely need to confirm, inside winbox, messages sent from a session
that does prompt for confirmation.

**On the laptop:** don't run that session without confirmation prompts, and set
`"isolatePeerMachines": true` in `~/.claude/settings.json`. winbox can send you messages.

## Maintenance

| What | How |
|---|---|
| Active rules | `sbx policy ls winbox --wide` |
| Blocked targets | `sbx policy log winbox` |
| Allow a target | add `HOST:443` to `allowlist.txt`, re-run `setup.ps1` |
| Revoke an allowance | `sbx policy rm network --sandbox winbox --resource HOST:443` |
| Check the SSH block | `sbx exec winbox ssh-add -l` should show no keys |
| Replace the token | `sbx secret set github --sandbox winbox -f` |
| Stop | `sbx stop winbox` |
| Delete everything | `sbx rm winbox`, `sbx secret rm github --sandbox winbox` |

If `sbx` asks to allow an unknown target, only allow what you expect.

Inside the sandbox, Claude has `sudo` and its own Docker daemon. Installed packages persist
until `sbx rm`. Package sources like `registry.npmjs.org:443`, `pypi.org:443`, and
`files.pythonhosted.org:443` or `repo.maven.apache.org:443` need to be allowed for that.

Always enter a port: a hostname without one allows
[every port](https://docs.docker.com/ai/governance/reference/network-rules/#hostname-patterns),
including SSH. Combined with a forwarded SSH agent, that would let you push past the read-only
token. `setup.ps1` disables forwarding for this reason too; leave it off.

## Residual risks

- `sbx`'s Claude template brings its **own network rules**, which apply in addition to
  `allowlist.txt`. Check the actually allowed targets with `sbx policy ls winbox --wide`.
- Claude can't read the token and login, but can **use** them while the sandbox is running.
- Allowed targets can also be used for data exfiltration.
- Settings inside the sandbox are not a boundary, since Claude has `sudo` there. Only what's
  enforced on the host is effective.
- Transcripts of the Remote Control session live on Anthropic's servers.
- `sbx` changes fast. Remote Control was already
  [broken by an update once](https://github.com/docker/sbx-releases/issues/664).

## Known issues

- Pure server mode (`claude remote-control`): the
  [fix](https://github.com/docker/sbx-releases/issues/483) is less clearly confirmed, hence the
  interactive variant used here.
- [Session MCP returns 403](https://github.com/docker/sbx-releases/issues/917) (open as of
  2026-11-30).

## Test Setup

`setup.ps1`'s control flow and argument passing are checked in a PowerShell container against a
stand-in `sbx` that records its arguments; see "Testing" in `CLAUDE.md` for the stub and the
exact command.

**Not covered by that stub:** real `sbx` behavior, Windows PowerShell 5.1, login, the GitHub
token, network rules, Remote Control, and messages between sessions. Those have to be checked by
hand against a real sandbox, using the commands under "Setup" and "Maintenance" above.
