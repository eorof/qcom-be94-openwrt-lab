param(
    [Parameter(Mandatory,Position=0)][string]$LocalPath,
    [Parameter(Mandatory,Position=1)][string]$RemotePath,
    [switch]$FromRouter
)
$taskRoot = Split-Path $PSScriptRoot -Parent
$copyPaths = if ($FromRouter) { @("root@192.168.0.1:$RemotePath", $LocalPath) } else { @($LocalPath, "root@192.168.0.1:$RemotePath") }
& scp.exe -O -P 2222 -i "$taskRoot/private/router_rsa" `
    -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes `
    -o "UserKnownHostsFile=$taskRoot/private/known_hosts" `
    -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa `
    @copyPaths
if ($LASTEXITCODE) { throw "SCP failed with status $LASTEXITCODE" }
