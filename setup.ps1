<#
Sets up an isolated Claude Code sandbox with Docker Sandboxes (sbx).
The first run creates it. Later runs only re-apply allowlist.txt and denylist.txt.
#>
param(
    [string]$Name = "winbox",
    [int]$Cpus = 0,      # 0 = all host CPUs
    [string]$Memory      # e.g. 24g; sbx default is 50% of host RAM, at most 32g
)

$ErrorActionPreference = "Stop"

function Invoke-Sbx {
    & sbx @args
    if ($LASTEXITCODE -ne 0) { throw "'sbx $args' failed with exit code $LASTEXITCODE" }
}

function Get-HostList($file) {
    $lines = Get-Content (Join-Path $PSScriptRoot $file) |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith("#") }
    $lines -join ","
}

if (-not (Get-Command sbx -ErrorAction SilentlyContinue)) {
    throw "sbx not found. Install it with 'winget install -h Docker.sbx' and open a new terminal."
}

$sandboxes = @(& sbx ls -q)
if ($LASTEXITCODE -ne 0) { throw "'sbx ls' failed. Did you run 'sbx login'?" }
$isNew = $sandboxes -notcontains $Name

if ($isNew) {
    & sbx policy init deny-all
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Could not set the deny-all preset, probably because a preset already exists."
        Write-Warning "Check 'sbx policy ls'. 'sbx policy reset' starts over and deletes all custom rules."
        if ((Read-Host "Continue with the existing policy? (y/N)") -ne "y") { exit 1 }
    }

    # host-wide settings, they affect every sandbox on this machine
    Invoke-Sbx settings set claude.remoteControl true
    Invoke-Sbx settings set ssh.agentForwardingEnabled false
    Invoke-Sbx settings set sandbox.fuse false
    Invoke-Sbx settings set telemetry.disabled true
    Invoke-Sbx daemon restart

    # no workspace path: nothing from the Windows file system gets mounted
    $create = @("create", "--name", $Name, "--skills=off", "--static-mcp", "none")
    if ($Cpus -gt 0) { $create += @("--cpus", $Cpus) }
    if ($Memory) { $create += @("--memory", $Memory) }
    $create += "claude"
    Invoke-Sbx @create
} else {
    Write-Host "Sandbox '$Name' exists, only applying network rules."
}

Invoke-Sbx policy deny network --sandbox $Name (Get-HostList "denylist.txt")
Invoke-Sbx policy allow network --sandbox $Name (Get-HostList "allowlist.txt")

if ($isNew) {
    Write-Host "`nPaste a GitHub token with read-only access (Contents: Read-only)."
    Invoke-Sbx secret set github --sandbox $Name
}

Write-Host "`nActive network rules:"
Invoke-Sbx policy ls $Name

Write-Host "`nStart with:  sbx run --name $Name -- --remote-control $Name"
