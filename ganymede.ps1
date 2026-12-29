# Ganymede. Only a new profile and synthetic programs are used.
param(
 [ValidateSet('atlas','controls')][string]$Mission='atlas',
 [ValidateSet('all','network','storage','offline','erase','explain')][string]$Focus='all',
 [switch]$Visible, [switch]$Json, [switch]$Verbose, [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
if ($Focus -eq 'explain') { Get-Content "$PSScriptRoot/PLAN.md"; return }
. "$PSScriptRoot/observe.ps1"

function New-Marker { [guid]::NewGuid().ToString('N') }
function Read-Action($name) { Get-Content "$PSScriptRoot/browser/$name.js" -Encoding UTF8 -Raw }
function Check($name,$ok,$qualified=$true) {
    $checks[$name] = if (!$qualified) {'UNKNOWN'} elseif ($ok) {'PASS'} else {'FAIL'}
}
function Play-Program($token,$offline) {
    $action = (Read-Action 'play').Replace('GANYMEDE_TOKEN',$token).Replace('GANYMEDE_OFFLINE',$offline)
    Run-BrowserCommand $action
}

$site = 'https://atlas.staticdomains.app/'
$assets = @($site) + @(Get-Content "$PSScriptRoot/assets.txt" | ForEach-Object { $site.TrimEnd('/') + ($_ -split '  ')[1] })
$marker = New-Marker
$auditTag = New-Marker
$channelControls=[ordered]@{socket=$false;transport=$false;workerSocket=$false;workerTransport=$false}
$checks = [ordered]@{}
foreach ($key in 'controlPost controlWorker controlStorage controlDeletion controlCookie controlDatabase controlOffline controlExecution controlRetained controlSocket controlTransport controlWorkerSocket controlWorkerTransport' -split ' ') {$checks[$key]='NOT RUN'}
if ($Mission -eq 'atlas') {
    foreach ($key in 'import janus offlineImport offlineJanus decoder reconstruction mutations bank delivery markers channels persistence inert erase' -split ' ') {$checks[$key]='NOT RUN'}
}
$report = [ordered]@{
    channelControls=$channelControls; mission=$Mission; focus=$Focus; time=[datetime]::UtcNow.ToString('o'); checks=$checks
    online=(New-Marker); offline=(New-Marker); cleanup=$false; requests=@(); responses=@()
    failures=@(); blocked=@(); matches=0; channels=0; writes=0; verdict='UNKNOWN'
}
$markerPattern = $report.online+'|'+$report.offline
$profileDir = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) "ganymede-$marker"))
$buffer = [ArraySegment[byte]]::new([byte[]]::new(65536))
$follow = @{autoAttach=$true;waitForDebuggerOnStart=$true;flatten=$true}
$disconnected = @{offline=$true;latency=0;downloadThroughput=-1;uploadThroughput=-1}
$fixtureFilter = @{patterns=@(@{urlPattern='https://ganymede.invalid/*'})}
$workers=@{}; $observed=@{}; $pending=@{}; $serial=0; $phase='control'
$created=$false; $chromeProcess=$null; $socket=$null
try {
    $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") |
        Where-Object {Test-Path -LiteralPath $_} | Select-Object -First 1
    if (!$chrome) {throw 'Install Chrome or Edge first.'}
    $null = New-Item -Path $profileDir -ItemType Directory
    $created=$true
    Start-Observer
    $report.browser = (Invoke-CommandLine 'Browser.getVersion').product
    foreach ($domain in 'Page','Runtime','Network','DOMStorage') { $null=Invoke-CommandLine "$domain.enable" }
    $null=Invoke-CommandLine 'Target.setAutoAttach' $follow
    $null=Invoke-CommandLine 'Fetch.enable' $fixtureFilter
    Open-Document 'https://ganymede.invalid/'
    $control = Run-BrowserCommand (Read-Action 'control').Replace('GANYMEDE_TOKEN',$marker)
    $null=Invoke-CommandLine 'Fetch.disable'
    $null=Invoke-CommandLine 'Network.emulateNetworkConditions' $disconnected
    $null=Run-BrowserCommand "fetch('/offline').catch(()=>false)"
    $null=Invoke-CommandLine 'Network.emulateNetworkConditions' @{offline=$false;latency=0;downloadThroughput=-1;uploadThroughput=-1}
    foreach ($key in $channelControls.Keys) {
        $name='control'+$key.Substring(0,1).ToUpper()+$key.Substring(1)
        Check $name $true $channelControls[$key]
    }
    Check controlPost $observed.post
    Check controlWorker $observed.worker
    Check controlStorage $observed.storage
    Check controlDeletion $observed.deletion
    Check controlCookie ($control.cookie -eq "witness=$marker")
    Check controlDatabase $control.database
    Check controlOffline $observed.offline
    Check controlExecution ($control.signal -eq $marker)
    Check controlRetained ($control.retained -eq $marker)
    if ($checks.Values -contains 'FAIL') {throw 'Observer control failed'}
    if ($Mission -eq 'atlas') {
        # Record from before navigation. Never reset on the first cast.
        $phase='delivery'
        $null=Invoke-CommandLine 'Page.addScriptToEvaluateOnNewDocument' @{
            source="document.addEventListener('securitypolicyviolation',e=>console.info('$auditTag',e.blockedURI.split('?')[0]))"
        }
        Open-Document $site
        $report.before=Run-BrowserCommand (Read-Action storage)
        $phase='online'
        $first = Play-Program $report.online 'false'
        Check import ($first.bound -and $first.name -ceq ('dispatch_'+$report.online))
        Check janus $first.probe

        # Apply the network override on the page. Workers remain under independent observation.
        $null=Invoke-CommandLine 'Network.emulateNetworkConditions' $disconnected
        $phase='offline'
        $second = Play-Program $report.offline 'true'
        Check offlineImport ($second.bound -and $second.name -ceq ('dispatch_'+$report.offline))
        Check offlineJanus $second.probe
        Check decoder $second.decoder
        Check reconstruction $second.code
        Check mutations $second.mutations
        Check bank $second.bank
        Check inert ($first.inert -and $second.inert)
        $null=Run-BrowserCommand 'new Promise(resolve=>setTimeout(resolve,400))'
        $report.after=Run-BrowserCommand (Read-Action storage)
        $cookies=(Invoke-CommandLine 'Network.getCookies' @{urls=@($site)}).cookies
        $report.cookieCount=@($cookies).Count
        $report.erasure=Run-BrowserCommand (Read-Action erase).Replace('GANYMEDE_TOKEN',$report.offline)
        $report.erasure | Add-Member recentRemoved $false
        $report.erasure | Add-Member historyRemoved $false
        $historyKeys=@($report.after.session | Where-Object { $_.StartsWith('atlas.multiverse.2:') })
        $activeWorkers=$workers.Count
        $remainingHistory=@($historyKeys)
        $phase='erase'
        $null=Invoke-CommandLine 'Network.emulateNetworkConditions' @{offline=$false;latency=0;downloadThroughput=-1;uploadThroughput=-1}
        $loaded=$false
        $null=Run-BrowserCommand (Read-Action confirm)
        Wait-Document $site
        $scriptText=(Read-Action after).Replace('GANYMEDE_TOKEN',$report.offline).Replace('GANYMEDE_ONLINE',$report.online)
        $reset=Run-BrowserCommand $scriptText.Replace('GANYMEDE_START',[string]$report.erasure.time)
        foreach ($k in 'fresh','empty','scoped','clean') {$report.erasure | Add-Member $k $reset.$k}
        $report.erasure | Add-Member atlasHistoryRemoved ($historyKeys.Count -gt 0 -and !$remainingHistory.Count)
        $report.erasure | Add-Member workerDetached ($activeWorkers -gt 0 -and $workers.Count -eq 0)
        $report.reset=Run-BrowserCommand (Read-Action storage)
        $report.cookieCount+=@((Invoke-CommandLine 'Network.getCookies' @{urls=@($site)}).cookies).Count
        $e=$report.erasure
        Check erase ($e.populated -and $e.cancelled -and $e.confirmed -and $e.recentRemoved -and $e.historyRemoved -and
            $e.atlasHistoryRemoved -and $e.workerDetached -and $e.fresh -and $e.empty -and $e.scoped -and $e.clean)

        $report.workerAssets=@($report.requests | Where-Object worker).Count
        $persistent = @($report.reset.local)+@($report.reset.databases)+@($report.reset.caches)+@($report.reset.registrations)+@($report.after.local)+@($report.after.databases)+@($report.after.caches)+@($report.after.registrations)
        $report.onlineWitness=$first
        $report.offlineWitness=$second
        Check persistence (!$persistent.Count -and !$report.writes -and !$report.cookieCount)
        Check delivery (@($report.requests | Where-Object url -eq $site).Count -eq 2 -and !@($report.requests | Where-Object { !$_.permitted }).Count) ($report.workerAssets -gt 0)
        Check markers ($report.matches -eq 0) ($report.workerAssets -gt 0)
        Check channels ($report.channels -eq 0) ($report.channels -gt 0 -or !($channelControls.Values -contains $false))
        Check offlineSilence (!@($report.requests | Where-Object phase -eq 'offline').Count)
        Check assets (@($assets | Where-Object {$_ -cnotin $report.requests.url}).Count -eq 0)
    }
} catch {
    $report.error = $_.Exception.Message
    $report.location = $_.InvocationInfo.ScriptLineNumber
} finally {
    try {Stop-Observer} catch {$report.cleanup=$false}
}
if ($checks.Values -contains 'FAIL') {$report.verdict='FAIL'}
elseif (!$report.error -and $report.cleanup -and !($checks.Values -contains 'UNKNOWN') -and !($checks.Values -contains 'NOT RUN')) {$report.verdict='PASS'}
$raw = ConvertTo-Json $report -Depth 10
if ($ReportPath) {
    $file = [IO.File]::Open($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ReportPath),'CreateNew','Write')
    try { $bytes=[Text.Encoding]::UTF8.GetBytes($raw); $file.Write($bytes,0,$bytes.Length) } finally {$file.Dispose()}
}
if ($Json) { $raw }
else {
    "GANYMEDE   $Mission   $($report.browser)   $($report.verdict)"
    $views=@{network='delivery|markers|channels|assets|offlineSilence';storage='persistence|controlStorage|controlDeletion|controlCookie|controlDatabase|controlRetained';offline='offline|mutations|decoder|reconstruction|bank';erase='erase|controlRetained|controlDeletion';all='.'}
    foreach ($name in $checks.Keys | Where-Object {$_ -match $views[$Focus]}) { '{0,-24} {1}' -f $name,$checks[$name] }
    if ($report.error) {"Stopped at $($report.location) - $($report.error)"}
    foreach ($blocked in $report.blocked) {"Blocked by page policy: $blocked"}
    "Observed requests: $($report.requests.Count)    Marker matches: $($report.matches)"
    if ($Verbose) {$report.requests | ForEach-Object {"$($_.phase) $($_.method) $($_.url)"}}
    "Profile removed: $($report.cleanup)"
}
if ($report.verdict -eq 'FAIL') {exit 1}
if ($report.verdict -ne 'PASS') {exit 2}
exit 0
