# Classify the event stream outside Atlas. Preserve phases and worker attribution.
def grade: if . then "PASS" else "FAIL" end;
def tokens: $online+"|"+$offline;
([$site] + [$assets|split("\n")[]|select(length>0)|$site+split("  /")[1]]) as $allowed |
([$d[] + {phase:"delivery"}]+[$f[] + {phase:"online"}]+[$s[] + {phase:"offline"}]+[$e[] + {phase:"erase"}]) as $events |
def removed($key): any($e[]; .method=="DOMStorage.domStorageItemRemoved" and
 .params.storageId.isLocalStorage==false and .params.storageId.securityOrigin==($site|rtrimstr("/")) and .params.key==$key);
def workers: reduce .[] as $x ([];
 if $x.method=="Target.attachedToTarget" and $x.params.targetInfo.type=="worker" then .+[$x.params.sessionId]
 elif $x.method=="Target.detachedFromTarget" then .-[$x.params.sessionId] else . end);
($populated + $cleared + {
 recentRemoved:removed("atlas.recent.v1"),
 historyRemoved:removed("atlas.multiverse.2:ganymede-"+$offline),
 atlasHistoryRemoved:([$after.session[]|select(startswith("atlas.multiverse.2:"))] |
    length>0 and all(.[]; removed(.))),
 workerDetached:((($d+$f+$s)|workers|length)>0 and ($events|workers|length)==0)
}) as $erasure |
[$events[]|select(.method=="Network.requestWillBeSent")|
 .params.request as $r | .params.requestId as $id |
 ($allowed|index($r.url)!=null) as $listed |
 {id:$id,blocked:([$events[]|select(.method=="Network.loadingFailed" and .params.requestId==$id)|.params.blockedReason][0]),
  status:([$events[]|select(.method=="Network.responseReceived" and .params.requestId==$id)|.params.response.status][0]),
  url:(if $listed then $r.url else $r.url|split("?")[0]|gsub(tokens;"[fixture]") end),
  phase,method:$r.method,worker:(.sessionId!=$tab),body:($r.hasPostData//false),
  permitted:($listed and $r.method=="GET" and .phase!="offline" and ($r.hasPostData!=true) and (if $r.url==$site then (.phase=="delivery" or .phase=="erase") and .sessionId==$tab and .params.type=="Document" else .phase!="erase" end))}] as $requests |
([$events[]|select(.method|startswith("Network."))|select(tostring|test(tokens))]|length) as $matches |
([$events[]|select(.method|test("^Network\\.(webSocketCreated|webSocketFrameSent|webTransportCreated)$"))]|length) as $channels |
([$events[]|select(.params.storageId.isLocalStorage and .params.newValue!=null)]|length) as $writes |
([$requests[]|select(.worker)]|length) as $workerAssets |
{erasure:$erasure,reset:$reset,online:$online,offline:$offline,onlineWitness:$a,offlineWitness:$b,before:$before,after:$after,requests:$requests,
 matches:$matches,channels:$channels,writes:$writes,workerAssets:$workerAssets,cookieCount:$cookies,
 blocked:[$events[]|select(.method=="Runtime.consoleAPICalled" and .params.args[0].value==$tag)|.params.args[1].value],
 failures:[$events[]|select(.method=="Network.loadingFailed")|.params.errorText],
 responses:[$events[]|select(.method=="Network.responseReceived")|.params.response.status],
 checks:($checks + {
   import: ($a.bound and $a.name==("dispatch_"+$online)|grade),
   janus: ($a.probe|grade),
   offlineImport: ($b.bound and $b.name==("dispatch_"+$offline)|grade),
   offlineJanus: ($b.probe|grade),
   decoder: ($b.decoder|grade),
   reconstruction: ($b.code|grade),
   mutations: ($b.mutations|grade),
   bank: ($b.bank|grade),
   inert: ($a.inert and $b.inert|grade),
   persistence: ($writes==0 and $cookies==0 and ([$reset.local[],$reset.databases[],$reset.caches[],$reset.registrations[],$after.local[],$after.databases[],$after.caches[],$after.registrations[]]|length)==0|grade),
   delivery: (if $workerAssets==0 then "UNKNOWN" else (all($requests[]; .permitted) and [$requests[]|select(.url==$site)|.phase]==["delivery","erase"])|grade end),
   markers: (if $workerAssets==0 then "UNKNOWN" else ($matches==0|grade) end),
   channels: (if $channels>0 then "FAIL" elif all("socket","transport","workerSocket","workerTransport"; $controls[.]==true) then "PASS" else "UNKNOWN" end),
   assets: ((($allowed-[$requests[].url])|length)==0|grade),
   offlineSilence: (all($requests[]; .phase!="offline")|grade),
   erase: (all("populated","cancelled","confirmed","fresh","empty","scoped","clean","historyRemoved","atlasHistoryRemoved","recentRemoved","workerDetached"; $erasure[.]==true)|grade)
 })}
