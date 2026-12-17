$ErrorActionPreference = 'Stop'
$script:RouterAddress = 'http://192.168.0.1'
$script:RouterCookie = Join-Path $env:TEMP 'codex-router-session.cookies'

function Get-RouterSession {
    $page = Get-Content -Raw (Join-Path $env:TEMP 'codex-router-status.html')
    $session = [regex]::Match($page, '"sessionid":"([a-f0-9]+)"').Groups[1].Value
    if (-not $session) { throw 'No authenticated router session found' }
    return $session
}

function Invoke-RouterRpc {
    param([string]$Object, [string]$Method, [hashtable]$Arguments = @{})
    if ($Object -eq 'iwinfo' -and $Method -eq 'uci_set_commit' -and $Arguments.cmd.Length -gt 120) {
        throw 'Long vendor command calls caused rpcd timeouts. Use the working SSH connection for commands longer than 120 characters.'
    }
    $requestPath = Join-Path $env:TEMP ('codex-router-rpc-' + [guid]::NewGuid() + '.json')
    try {
        @{jsonrpc='2.0'; id=1; method='call'; params=@((Get-RouterSession), $Object, $Method, $Arguments)} |
            ConvertTo-Json -Depth 15 -Compress | Set-Content -Encoding utf8NoBOM $requestPath
        $response = & curl.exe --noproxy '*' -sS --max-time 30 -b $script:RouterCookie -H 'Content-Type: application/json' --data-binary "@$requestPath" "$script:RouterAddress/cgi-bin/luci/admin/ubus"
        if ($LASTEXITCODE) { throw "Router transport failed: $LASTEXITCODE" }
        $reply = $response | ConvertFrom-Json
        if ($reply.error) { throw ($reply.error | ConvertTo-Json -Compress) }
        if ($reply.result[0] -ne 0) { throw "RPC $Object.$Method failed with status $($reply.result[0])" }
        return $reply.result[1]
    } finally {
        Remove-Item -LiteralPath $requestPath -ErrorAction SilentlyContinue
    }
}

function Invoke-RouterShell {
    param([Parameter(Mandatory)][string]$Command)
    Invoke-RouterRpc iwinfo uci_set_commit @{cmd="( $Command ) > /tmp/codex-research.out 2>&1"} | Out-Null
    $result = Invoke-RouterRpc file exec @{command='/usr/bin/head'; params=@('-n', '4000', '/tmp/codex-research.out')}
    return $result.stdout
}
