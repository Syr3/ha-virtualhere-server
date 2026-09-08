<#
.SYNOPSIS
    Deploys the VirtualHere USB Server local app to Home Assistant OS.

.DESCRIPTION
    Copies virtualhere-server/ to /mnt/data/supervisor/apps/local/ on the HAOS
    host and asks the Supervisor to rescan local apps.

    After running this: Settings -> Add-ons/Apps -> Store -> (three dots) ->
    Check for updates, then install "VirtualHere USB Server" from Local add-ons.

.EXAMPLE
    .\deploy.ps1
    .\deploy.ps1 -HaHost 192.168.1.50 -Port 22222
#>
[CmdletBinding()]
param(
    [string]$HaHost = 'homeassistant.local',
    [int]   $Port   = 22222,
    [string]$User   = 'root'
)

$ErrorActionPreference = 'Stop'

$src    = Join-Path $PSScriptRoot 'virtualhere-server'
$target = '/mnt/data/supervisor/apps/local/'
$remote = "$User@$HaHost"

if (-not (Test-Path $src)) { throw "Source folder not found: $src" }

# CRLF in run.sh makes the container fail to start with a confusing error.
$runSh = Join-Path $src 'run.sh'
if ((Get-Content -Raw -Path $runSh) -match "`r`n") {
    throw "run.sh contains CRLF line endings. Convert it to LF before deploying."
}

Write-Host "Deploying $src -> ${remote}:$target" -ForegroundColor Cyan

# -O forces the legacy SCP protocol. The HAOS host has no
# /usr/libexec/sftp-server, so the modern SFTP-based transfer that scp now
# defaults to fails with "Connection closed".
& scp -O -P $Port -r $src "${remote}:$target"
if ($LASTEXITCODE -ne 0) { throw "scp failed with exit code $LASTEXITCODE" }

Write-Host 'Reloading Supervisor app list...' -ForegroundColor Cyan
& ssh -p $Port $remote 'ha store reload'
if ($LASTEXITCODE -ne 0) { throw "ha store reload failed with exit code $LASTEXITCODE" }

Write-Host ''
Write-Host 'Done.' -ForegroundColor Green
Write-Host 'Next: HA -> Settings -> Add-ons/Apps -> Store -> ... -> Check for updates,'
Write-Host '      then install "VirtualHere USB Server" under Local add-ons.'
