# Classify the event stream outside Atlas. Preserve phases and worker attribution.
def grade: if . then "PASS" else "FAIL" end;
def tokens: $online+"|"+$offline;
([$site] + [$assets|split("\n")[]|select(length>0)|$site+split("  /")[1]]) as $allowed |
([$d[] + {phase:"delivery"}]+[$f[] + {phase:"online"}]+[$s[] + {phase:"offline"}]) as $events |
[$events[]|select(.method=="Network.requestWillBeSent")|
 .params.request as $r | .params.requestId as $id |
 ($allowed|index($r.url)!=null) as $listed |
 {id:$id,blocked:([$events[]|select(.method=="Network.loadingFailed" and .params.requestId==$id)|.params.blockedReason][0]),
  status:([$events[]|select(.method=="Network.responseReceived" and .params.requestId==$id)|.params.response.status][0]),
  url:(if $listed then $r.url else $r.url|split("?")[0]|gsub(tokens;"[fixture]") end),
  phase,method:$r.method,worker:(.sessionId!=$tab),body:($r.hasPostData//false),
  permitted:($listed and $r.method=="GET" and (.phase!="offline") and ($r.hasPostData!=true))}] as $requests |
([$events[]|select(.method|startswith("Network."))|select(tostring|test(tokens))]|length) as $matches |
([$events[]|select(.method|test("^Network\\.(webSocketCreated|webSocketFrameSent|webTransportCreated)$"))]|length) as $channels |
([$events[]|select(.params.storageId.isLocalStorage and .params.newValue!=null)]|length) as $writes |
([$requests[]|select(.worker)]|length) as $workerAssets |
{online:$online,offline:$offline,onlineWitness:$a,offlineWitness:$b,before:$before,after:$after,requests:$requests,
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
   persistence: ($writes==0 and $cookies==0 and ([$after.local[],$after.databases[],$after.caches[],$after.registrations[]]|length)==0|grade),
   delivery: (if $workerAssets==0 then "UNKNOWN" else (all($requests[]; .permitted) and ([$requests[]|select(.url==$site)]|length)==1)|grade end),
   markers: (if $workerAssets==0 then "UNKNOWN" else ($matches==0|grade) end),
   channels: (if $channels==0 then "UNKNOWN" else "FAIL" end),
   assets: ((($allowed-[$requests[].url])|length)==0|grade),
   offlineSilence: (all($requests[]; .phase!="offline")|grade),
   erase: (if $b.eraseOffered then "UNKNOWN" else "NOT RUN" end)
 })}
