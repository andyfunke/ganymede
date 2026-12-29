# Bash and Zsh use this same mission. jq reads Chrome's JSON.
set -eu
umask 077
mission=atlas; focus=all; visible=false; verbose=false; json=false
for option in "$@"; do
    case "$option" in
        atlas|controls) mission=$option ;;
        network|storage|erase|offline|all) focus=$option ;;
        explain) cat "$root/PLAN.md"; exit 0 ;;
        --visible) visible=true ;;
        --verbose) verbose=true ;;
        --json) json=true ;;
        *) echo "Unknown argument: $option" >&2; exit 2 ;;
    esac
done
command -v jq >/dev/null || { echo 'Requires jq for browser JSON' >&2; exit 2; }
if [[ -z ${CHROME:-} ]]; then
    CHROME='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
    if [[ ! -x $CHROME ]]; then CHROME=$(command -v google-chrome || command -v chromium || true); fi
fi
[[ -x $CHROME ]] || { echo 'Set CHROME to the browser executable' >&2; exit 2; }
source "$root/shell/observe.sh"
base=${TMPDIR:-/tmp}
work=$(mktemp -d "$base/ganymede.XXXXXXXX")
pid=''
trap 'rc=$?; stop_observer; if (( rc != 0 )); then echo "UNKNOWN: mission interrupted" >&2; exit 2; fi' EXIT
trap 'exit 2' INT TERM HUP
marker() { od -An -N16 -tx1 /dev/urandom | tr -d ' \n'; }
control=$(marker); online=$(marker); offline=$(marker); tag=$(marker)
site=https://atlas.staticdomains.app/
follow='{"autoAttach":true,"waitForDebuggerOnStart":true,"flatten":true}'
disconnect='{"offline":true,"latency":0,"downloadThroughput":-1,"uploadThroughput":-1}'
play() { evaluate "$(sed "s/GANYMEDE_TOKEN/$1/g;s/GANYMEDE_OFFLINE/$2/g" "$root/browser/play.js")"; }
for stage in control delivery online offline erase; do : >"$work/$stage"; done
start_observer
for domain in Page Runtime Network DOMStorage; do call "$domain.enable"; done
call Target.setAutoAttach "$follow"

# Synthetic control site, fulfilled locally. Nothing from Atlas is intercepted.
call Fetch.enable '{"patterns":[{"urlPattern":"https://ganymede.invalid/*"}]}'
navigate 'https://ganymede.invalid/'
evaluate "$(sed "s/GANYMEDE_TOKEN/$control/g" "$root/browser/control.js")"
witness=$value
call Fetch.disable
call Network.emulateNetworkConditions "$disconnect"
evaluate "fetch('/offline').catch(()=>false)"
call Network.emulateNetworkConditions '{"offline":false,"latency":0,"downloadThroughput":-1,"uploadThroughput":-1}'

checks=$(jq -sc --arg tab "$tab" --arg marker "$control" --argjson w "$witness" '
    def grade: if . then "PASS" else "FAIL" end;
    def observe($method;$scheme;$scope):
      if any(.[]; .method==$method and (.sessionId!=$tab)==($scope=="worker") and
         .params.url==($scheme+"://127.0.0.1:1/"+$scope+"-"+$marker)) then "PASS" else "UNKNOWN" end;
    {
      controlSocket: observe("Network.webSocketCreated";"wss";"page"),
      controlTransport: observe("Network.webTransportCreated";"https";"page"),
      controlWorkerSocket: observe("Network.webSocketCreated";"wss";"worker"),
      controlWorkerTransport: observe("Network.webTransportCreated";"https";"worker"),
      controlPost: (any(.[]; .params.request.postData==$marker)|grade),
      controlWorker: (any(.[]; .sessionId!=$tab and .params.request.url==("data:text/plain,worker-"+$marker))|grade),
      controlStorage: (any(.[]; .params.newValue==$marker)|grade),
      controlDeletion: (any(.[]; .method=="DOMStorage.domStorageItemRemoved" and .params.key=="transient")|grade),
      controlCookie: ($w.cookie==("witness="+$marker)|grade),
      controlDatabase: ($w.database|grade),
      controlRetained: ($w.retained==$marker|grade),
      controlExecution: ($w.signal==$marker|grade),
      controlOffline: (any(.[]; .params.errorText=="net::ERR_INTERNET_DISCONNECTED")|grade)
    }' "$work/control")

channels=$(jq -c '{socket:(.controlSocket=="PASS"),transport:(.controlTransport=="PASS"),
    workerSocket:(.controlWorkerSocket=="PASS"),workerTransport:(.controlWorkerTransport=="PASS")}' <<<"$checks")
if [[ $mission == atlas && $checks != *FAIL* ]]; then
    phase=delivery
    call Page.addScriptToEvaluateOnNewDocument "$(jq -cn --arg source "document.addEventListener('securitypolicyviolation',e=>console.info('$tag',e.blockedURI.split('?')[0]))" '{source:$source}')"
    navigate "$site"
    evaluate "$(cat "$root/browser/storage.js")"
    before=$value
    phase=online
    play "$online" false
    first=$value

    # Apply browser disconnection to the page and keep watching workers.
    call Network.emulateNetworkConditions "$disconnect"
    phase=offline
    play "$offline" true
    second=$value
    evaluate 'new Promise(resolve=>setTimeout(resolve,400))'
    evaluate "$(cat "$root/browser/storage.js")"
    after=$value
    call Network.getCookies "{\"urls\":[\"$site\"]}"
    cookies=$(jq '.cookies|length' <<<"$result")
    evaluate "$(sed "s/GANYMEDE_TOKEN/$offline/g" "$root/browser/erase.js")"
    populated=$value
    start=$(jq -er '.time' <<<"$value")
    phase=erase
    call Network.emulateNetworkConditions '{"offline":false,"latency":0,"downloadThroughput":-1,"uploadThroughput":-1}'
    loaded=false
    evaluate "$(cat "$root/browser/confirm.js")"
    wait_document "$site"
    evaluate "$(sed "s/GANYMEDE_TOKEN/$offline/g;s/GANYMEDE_ONLINE/$online/g;s/GANYMEDE_START/$start/g" "$root/browser/after.js")"
    cleared=$value
    evaluate "$(cat "$root/browser/storage.js")"
    reset=$value
    call Network.getCookies "{\"urls\":[\"$site\"]}"
    cookies=$((cookies+$(jq '.cookies|length' <<<"$result")))
    summary=$(jq -nc --arg tab "$tab" --arg tag "$tag" --arg site "$site" \
        --arg online "$online" --arg offline "$offline" --argjson checks "$checks" \
        --argjson a "$first" --argjson b "$second" --argjson cookies "$cookies" \
        --argjson before "$before" --argjson after "$after" --rawfile assets "$root/assets.txt" \
        --slurpfile d "$work/delivery" --slurpfile f "$work/online" --slurpfile s "$work/offline" \
        --slurpfile e "$work/erase" --argjson populated "$populated" --argjson cleared "$cleared" \
        --argjson reset "$reset" --argjson controls "$channels" \
        -f "$root/shell/observations.jq")
else
    summary=$(jq -cn --argjson checks "$checks" '{checks:$checks}')
fi
stop_observer
trap - EXIT
[[ ! -e $work ]] || exit 2
report=$(jq -c --argjson controls "$channels" --arg browser "$version" --arg mission "$mission" --arg focus "$focus" '
    . + {channelControls:$controls,browser:$browser,mission:$mission,focus:$focus,cleanup:true,time:(now|todate),
    verdict:(if any(.checks[]; .=="FAIL") then "FAIL" elif all(.checks[]; .=="PASS") then "PASS" else "UNKNOWN" end)}' <<<"$summary")
if [[ $json == true ]]; then
    printf '%s\n' "$report"
else
    jq -r --arg view "$focus" '
        {network:"delivery|markers|channels|assets|offlineSilence",storage:"persistence|controlStorage|controlDeletion|controlCookie|controlDatabase|controlRetained",offline:"offline|mutations|decoder|reconstruction|bank",erase:"erase|controlRetained|controlDeletion",all:"."} as $groups |
        "GANYMEDE   \(.mission)   \(.browser)   \(.verdict)",(.checks|to_entries[]|select(.key|test($groups[$view];"i"))|"\(.key)  \(.value)"),(.blocked[]?|"Blocked by page policy: "+.)' <<<"$report"
    if [[ $verbose == true ]]; then jq -r '.requests[]?|"\(.phase) \(.method) \(.url)"' <<<"$report"; fi
fi
case $(jq -r '.verdict' <<<"$report") in PASS) exit 0 ;; FAIL) exit 1 ;; *) exit 2 ;; esac
