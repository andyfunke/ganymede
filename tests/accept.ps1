# Independently check the evidence of a real mission, including unsupported erasure.
param([string]$Report)
$ErrorActionPreference = 'Stop'
function Confirm-Report($r) {
    foreach ($name in 'controlPost','controlWorker','controlStorage','controlDeletion','controlCookie','controlDatabase','controlOffline','controlExecution','import','janus','offlineImport','offlineJanus','decoder','reconstruction','mutations','bank') {
        if ($r.checks.$name -ne 'PASS') { throw "Missing positive witness $name" }
    }
    if ($r.checks.erase -ne 'NOT RUN' -or $r.verdict -eq 'PASS') {throw 'False erasure credit'}
    if ($r.online -eq $r.offline -or !$r.offline) {throw 'Fixture reused'}
    if ($r.requests[0].url -ne 'https://atlas.staticdomains.app/') {throw 'Missing navigation'}
    if (!($r.requests | Where-Object { $_.worker -and $_.url -like '*pyodide.asm.wasm' })) {throw 'Missing worker traffic'}
    if (!$r.cleanup) {throw 'Profile left behind'}
}
if ($Report) {
    Confirm-Report (Get-Content -Raw $Report | ConvertFrom-Json)
} else {
    $good = @{checks=@{};verdict='UNKNOWN';online='a';offline='b';cleanup=$true;requests=@(
        @{url='https://atlas.staticdomains.app/'},@{worker=$true;url='https://atlas.staticdomains.app/pyodide.asm.wasm'})}
    foreach ($key in 'controlPost','controlWorker','controlStorage','controlDeletion','controlCookie','controlDatabase','controlOffline','controlExecution','import','janus','offlineImport','offlineJanus','decoder','reconstruction','mutations','bank') { $good.checks[$key]='PASS' }
    $good.checks.erase='NOT RUN'
    Confirm-Report $good
    foreach ($fault in 'erase','offline','decoder','worker','navigation','cleanup') {
        $copy = $good | ConvertTo-Json -Depth 8 | ConvertFrom-Json
        switch ($fault) {
            erase {$copy.checks.erase='PASS'}
            offline {$copy.offline='a'}
            decoder {$copy.checks.decoder='UNKNOWN'}
            worker {$copy.requests[1].worker=$false}
            navigation {$copy.requests[0].url='other'}
            cleanup {$copy.cleanup=$false}
        }
        try { Confirm-Report $copy } catch { continue }
        throw "Missed $fault"
    }
}
'Oracle accepted'
