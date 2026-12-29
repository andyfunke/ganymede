# Native .NET WebSocket transport. Only connect to the new profile's page.
function Start-Observer {
    $options = @('--remote-debugging-port=0', ('--user-data-dir="' + $profileDir + '"'),
        '--no-first-run','--no-default-browser-check','--disable-background-networking',
        '--disable-extensions','--window-size=1440,950','about:blank')
    if (!$Visible) { $options = @('--headless=new') + $options }
    $script:chromeProcess = Start-Process -FilePath $chrome -ArgumentList $options -PassThru
    $portFile = Join-Path $profileDir DevToolsActivePort
    $limit = [datetime]::UtcNow.AddSeconds(20)
    do {
        Start-Sleep -Milliseconds 150
        if ([datetime]::UtcNow -gt $limit) { throw 'No new browser page' }
        if (!(Test-Path -LiteralPath $portFile)) { continue }
        $port = [int](Get-Content -LiteralPath $portFile -TotalCount 1)
        $pages = Invoke-RestMethod "http://127.0.0.1:$port/json/list" -TimeoutSec 5
        $page = $pages | Where-Object { $_.type -eq 'page' -and $_.url -eq 'about:blank' } | Select-Object -First 1
    } until ($page)
    $script:socket = [Net.WebSockets.ClientWebSocket]::new()
    $script:socket.Options.Proxy = $null
    $uri = [uri]$page.webSocketDebuggerUrl
    if ($uri.Host -ne '127.0.0.1' -or $uri.Port -ne $port) { throw 'Unexpected debugging address' }
    $socket.ConnectAsync($uri,[Threading.CancellationToken]::None).GetAwaiter().GetResult() | Out-Null
}

function Send-Command($method,$parameters=@{},$session='') {
    $script:serial++
    $command = @{id=$serial; method=$method; params=$parameters}
    if ($session) { $command.sessionId = $session }
    $script:pending[$serial] = $method
    $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $command -Depth 12 -Compress))
    $segment = [ArraySegment[byte]]::new($bytes)
    $socket.SendAsync($segment,'Text',$true,[Threading.CancellationToken]::None).GetAwaiter().GetResult() | Out-Null
}

function Receive-Message($cancel) {
    $stream = [IO.MemoryStream]::new()
    do {
        $part = $socket.ReceiveAsync($buffer,$cancel.Token).GetAwaiter().GetResult()
        if ($part.MessageType -eq 'Close') { throw 'Observer disconnected' }
        $stream.Write($buffer.Array,0,$part.Count)
    } until ($part.EndOfMessage)
    $json = [Text.Encoding]::UTF8.GetString($stream.ToArray())
    $stream.Dispose()
    $msg = ConvertFrom-Json -InputObject $json
    if ($phase -eq 'control') {
        if ($msg.method -eq 'Network.requestWillBeSent' -and $json.Contains($marker)) {
            if ($msg.params.request.postData -eq $marker) { $observed.post = $true }
            if ($msg.sessionId -and $msg.params.request.url.Contains('worker-')) { $observed.worker = $true }
        }
    } elseif ($msg.method -match '^Network\.') {
        if ($json -match $markerPattern) { $report.matches++ }
    }
    return $msg
}

function Observe-Event($event) {
    $p = $event.params
    $session = $event.sessionId
    switch ($event.method) {
        'Fetch.requestPaused' {
            # Only the artificial control origin is intercepted. No receiver is contacted.
            if (!$p.request.url.StartsWith('https://ganymede.invalid/')) {throw 'Unexpected interception'}
            Send-Command 'Fetch.fulfillRequest' @{requestId=$p.requestId;responseCode=200;
                responseHeaders=@(@{name='Content-Type';value='text/html'});body='PGh0bWw+PC9odG1sPg=='} $session
        }
        'Target.attachedToTarget' {
            $child = $p.sessionId
            if ($phase -ne 'control' -and $p.targetInfo.type -eq 'worker') { $workers[$child]=$true }
            Send-Command 'Network.enable' @{} $child
            Send-Command 'Target.setAutoAttach' $follow $child
            if ($phase -eq 'offline') { $report.newOfflineWorker=$true }
            Send-Command 'Runtime.runIfWaitingForDebugger' @{} $child
        }
        'Target.detachedFromTarget' { $workers.Remove($p.sessionId) }
        'Network.loadingFailed' {
            if ($phase -eq 'control' -and $p.errorText -eq 'net::ERR_INTERNET_DISCONNECTED') { $observed.offline = $true }
            if ($phase -ne 'control') {
                $report.failures += $p.errorText
                foreach ($request in $report.requests) {
                    if ($request.id -eq $p.requestId) { $request.failure=$p.errorText; $request.blocked=$p.blockedReason }
                }
            }
        }
        'Network.requestWillBeSent' {
            if ($phase -eq 'control') {break}
            $r = $p.request
            $allowed = $assets -ccontains $r.url
            $body = [bool]($r.hasPostData -or $r.postData)
            $ok = $allowed -and $r.method -ceq 'GET' -and !$body -and $phase -ne 'offline'
            if ($r.url -eq $site) {
                $prior=@($report.requests | Where-Object url -eq $site).Count
                $ok=$ok -and !$session -and $p.type -eq 'Document' -and (
                    ($phase -eq 'delivery' -and $prior -eq 0) -or ($phase -eq 'erase' -and $prior -eq 1))
            } elseif ($phase -eq 'erase') { $ok=$false }
            $label = if ($allowed) {$r.url} else {($r.url -split '[?#]')[0] -replace $markerPattern,'[fixture]'}
            $report.requests += [ordered]@{id=$p.requestId;phase=$phase;url=$label;method=$r.method;body=$body;worker=[bool]$session;permitted=$ok}
        }
        'Network.responseReceived' {
            if ($phase -ne 'control') {
                $report.responses += [int]$p.response.status
                foreach ($request in $report.requests) {
                    if ($request.id -eq $p.requestId) { $request.status=[int]$p.response.status }
                }
            }
        }
        {$_ -in 'Network.webSocketCreated','Network.webTransportCreated','Network.webSocketFrameSent'} {
            if ($phase -ne 'control') {$report.channels++; break}
            $scope = if ($session) {'worker'} else {'page'}
            if ($event.method -eq 'Network.webSocketCreated' -and $p.url -ceq "wss://127.0.0.1:1/$scope-$marker") {
                $channelControls[$(if ($session) {'workerSocket'} else {'socket'})]=$true
            }
            if ($event.method -eq 'Network.webTransportCreated' -and $p.url -ceq "https://127.0.0.1:1/$scope-$marker") {
                $channelControls[$(if ($session) {'workerTransport'} else {'transport'})]=$true
            }
        }
        'DOMStorage.domStorageItemAdded' {
            if ($phase -eq 'control' -and $p.newValue -eq $marker) { $observed.storage=$true }
            if ($phase -ne 'control' -and $p.storageId.isLocalStorage) { $report.writes++ }
        }
        'DOMStorage.domStorageItemUpdated' {
            if ($phase -ne 'control' -and $p.storageId.isLocalStorage) { $report.writes++ }
        }
        'DOMStorage.domStorageItemRemoved' {
            if ($phase -eq 'erase' -and !$p.storageId.isLocalStorage -and $p.storageId.securityOrigin -eq $site.TrimEnd('/')) {
                $script:remainingHistory=@($remainingHistory | Where-Object { $_ -cne $p.key })
                if ($p.key -eq 'atlas.recent.v1') {$report.erasure.recentRemoved=$true}
                if ($p.key -ceq ('atlas.multiverse.2:ganymede-'+$report.offline)) {$report.erasure.historyRemoved=$true}
            }
            if ($phase -eq 'control' -and $p.key -eq 'transient') { $observed.deletion=$true }
        }
        'Runtime.consoleAPICalled' {
            if ($p.args[0].value -eq $auditTag) { $report.blocked += $p.args[1].value }
        }
        'Page.loadEventFired' { $script:loaded=$true }
    }
}

function Invoke-CommandLine($method,$parameters=@{},$session='') {
    Send-Command $method $parameters $session
    $want = $serial
    $cancel = [Threading.CancellationTokenSource]::new(125000)
    try {
        do {
            $msg = Receive-Message $cancel
            if ($msg.method) { Observe-Event $msg; continue }
            $id = [int]$msg.id
            $name = $pending[$id]
            $pending.Remove($id)
            if ($msg.error) { throw "$name failed: $($msg.error.message)" }
            if ($id -eq $want) {
                if ($msg.result.exceptionDetails) {throw $msg.result.exceptionDetails.exception.description}
                return $msg.result
            }
        } while ($true)
    } finally { $cancel.Dispose() }
}

function Run-BrowserCommand($expression) {
    $answer = Invoke-CommandLine 'Runtime.evaluate' @{expression=$expression;awaitPromise=$true;returnByValue=$true}
    return $answer.result.value
}

function Open-Document($url) {
    $script:loaded=$false
    $nav = Invoke-CommandLine 'Page.navigate' @{url=$url}
    if ($nav.errorText) {throw $nav.errorText}
    Wait-Document $url
}

function Wait-Document($url) {
    $end=[datetime]::UtcNow.AddSeconds(40)
    while (!$loaded) {
        if ([datetime]::UtcNow -gt $end) { throw 'Page load timed out' }
        $null = Invoke-CommandLine 'Page.getFrameTree'
        Start-Sleep -Milliseconds 80
    }
    if ((Run-BrowserCommand 'location.href') -cne $url) {throw 'Destination changed'}
}

function Stop-Observer {
    if ($socket) {
        try {Send-Command 'Browser.close'} catch { }
        $socket.Dispose()
    }
    if ($chromeProcess -and !$chromeProcess.WaitForExit(8000)) {
        $chromeProcess.Kill()
        if (!$chromeProcess.WaitForExit(3000)) {return}
    }
    # This fresh, random directory belongs to this run alone.
    $expected = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) "ganymede-$marker"))
    if ($created -and $profileDir -ceq $expected) {
        Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction Stop
        $report.cleanup = !(Test-Path -LiteralPath $profileDir)
    }
}
