param(
    [Parameter(Position=0)][string]$Command,
    [string]$InputFile
)
$taskRoot = Split-Path $PSScriptRoot -Parent
$sshOptions = @('-p','2222','-i',"$taskRoot/private/router_rsa",
    '-o','IdentitiesOnly=yes','-o','BatchMode=yes','-o','StrictHostKeyChecking=yes',
    '-o',"UserKnownHostsFile=$taskRoot/private/known_hosts",
    '-o','HostKeyAlgorithms=+ssh-rsa','-o','PubkeyAcceptedAlgorithms=+ssh-rsa',
    '-o','ConnectTimeout=5','root@192.168.0.1')
if ($Command) {
    $sshOptions = @('-T') + $sshOptions + @($Command)
} else {
    $sshOptions = @('-t') + $sshOptions
}
if ($InputFile) {
    Get-Content -Raw -LiteralPath $InputFile | & ssh.exe @sshOptions
} else {
    & ssh.exe @sshOptions
}
if ($LASTEXITCODE) { throw "SSH command failed with status $LASTEXITCODE" }
