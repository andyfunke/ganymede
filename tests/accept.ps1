# Require observations, then deliberately break one at a time.
param([string]$Report="$PSScriptRoot/../evidence/win.json")
$ErrorActionPreference='Stop'
function Confirm-Report($r) {
    foreach ($key in 'controlPost controlWorker controlStorage controlDeletion controlCookie controlDatabase controlOffline controlExecution controlRetained controlSocket controlTransport controlWorkerSocket controlWorkerTransport import janus offlineImport offlineJanus decoder reconstruction mutations bank delivery markers channels persistence inert erase offlineSilence assets' -split ' ') {
        if ($r.checks.$key -ne 'PASS') {throw "Missing $key"}
    }
    if ($r.verdict -ne 'PASS' -or !$r.cleanup -or $r.online -eq $r.offline -or !$r.offline) {throw 'Incomplete mission'}
    foreach ($key in 'populated cancelled confirmed recentRemoved historyRemoved atlasHistoryRemoved workerDetached fresh empty scoped clean' -split ' ') {
        if ($r.erasure.$key -ne $true) {throw "Missing erasure evidence $key"}
    }
    foreach ($key in 'socket transport workerSocket workerTransport' -split ' ') {
        if ($r.channelControls.$key -ne $true) {throw "Missing channel evidence $key"}
    }
    if ($r.channels -ne 0 -or $r.matches -ne 0 -or $r.writes -ne 0) {throw 'Unexpected activity'}
    $site='https://atlas.staticdomains.app/'
    $pages=@($r.requests | Where-Object url -eq $site)
    if ($pages.Count -ne 2 -or $pages[0].phase -ne 'delivery' -or $pages[1].phase -ne 'erase') {throw 'Navigation'}
    if (!($r.requests | Where-Object { $_.worker -and $_.url -like '*pyodide.asm.wasm' })) {throw 'Worker'}
    $expected=@(Get-Content "$PSScriptRoot/../assets.txt" | ForEach-Object { $site.TrimEnd('/') + ($_ -split '  ')[1] })
    $actual=@($r.requests | Where-Object url -ne $site | ForEach-Object url)
    if (!$actual.Count -or (Compare-Object $expected $actual -CaseSensitive)) {throw 'Asset inventory'}
    if ($r.reset.session -notcontains 'ganymede.keep' -or $r.reset.session -contains 'atlas.recent.v1') {throw 'Reset storage'}
    foreach ($q in $r.requests) {
        if (!$q.permitted -or $q.body -or $q.method -ne 'GET' -or $q.status -ne 200 -or $q.phase -eq 'offline') {throw 'Request'}
    }
}
$raw=Get-Content -Raw $Report
Confirm-Report ($raw | ConvertFrom-Json)
foreach ($fault in 'erase','offline','worker','navigation','cleanup','channels','socket','transport','workerSocket','workerTransport','asset','reset','cancelled','fresh','workerDetached','recentRemoved','historyRemoved','atlasHistoryRemoved','empty','scoped','clean','populated','confirmed') {
    $copy=$raw | ConvertFrom-Json
    switch ($fault) {
        erase {$copy.checks.erase='NOT RUN'}
        offline {$copy.offline=$copy.online}
        worker {foreach ($q in $copy.requests) {$q.worker=$false}}
        navigation {$copy.requests[-1].phase='online'}
        cleanup {$copy.cleanup=$false}
        channels {$copy.channels=1}
        {$_ -in 'socket','transport','workerSocket','workerTransport'} {$copy.channelControls.$fault=$false}
        asset {$copy.requests[1].url+='?leak'}
        reset {$copy.reset.session=@()}
        default {$copy.erasure.$fault=$false}
    }
    try {Confirm-Report $copy} catch {continue}
    throw "Missed $fault"
}
'Oracle accepted'
