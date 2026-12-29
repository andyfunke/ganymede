# The shell owns both ends of the browser command channel. No listening port.
start_observer() {
    mkfifo "$work/in" "$work/out"
    exec 7<>"$work/in" 8<>"$work/out"
    local headless=()
    if [[ $visible == false ]]; then headless=(--headless=new); fi
    "$CHROME" --remote-debugging-pipe --user-data-dir="$work/profile" \
        --no-first-run --no-default-browser-check --disable-extensions \
        --disable-background-networking --window-size=1440,950 \
        "${headless[@]}" about:blank 3<&7 4>&8 7>&- 8>&- >"$work/chrome" 2>&1 &
    pid=$!
    serial=0
    tab=''
    loaded=false
    phase=control
    # Commands and events share this stream until the mission closes.
    call Browser.getVersion '{}' ''
    version=$(jq -er '.product' <<<"$result")
    call Target.getTargets '{}' ''
    target=$(jq -er '[.targetInfos[]|select(.type=="page" and .url=="about:blank")][0].targetId' <<<"$result")
    call Target.attachToTarget "{\"targetId\":\"$target\",\"flatten\":true}" ''
    tab=$(jq -er '.sessionId' <<<"$result")
}

send_command() {
    local method=$1 params=$2 session=$3 prefix=''
    serial=$((serial+1))
    if [[ -n $session ]]; then prefix="\"sessionId\":\"$session\","; fi
    printf '{"id":%d,%s"method":"%s","params":%s}\0' "$serial" "$prefix" "$method" "$params" >&7
}

observe_event() {
    local child sid rid
    case "$msg" in
        *'"method":"Target.attachedToTarget"'*)
            # The browser reports our own page attachment too.
            if [[ $msg == *'"type":"page"'* && -z $tab ]]; then return 0; fi
            child=$(jq -er '.params.sessionId' <<<"$msg")
            send_command Network.enable '{}' "$child"
            send_command Target.setAutoAttach "$follow" "$child"
            send_command Runtime.runIfWaitingForDebugger '{}' "$child"
            ;;
        *'"method":"Fetch.requestPaused"'*)
            sid=$(jq -er '.sessionId' <<<"$msg")
            rid=$(jq -er 'select(.params.request.url|startswith("https://ganymede.invalid/"))|.params.requestId' <<<"$msg")
            send_command Fetch.fulfillRequest "{\"requestId\":\"$rid\",\"responseCode\":200,\"responseHeaders\":[{\"name\":\"Content-Type\",\"value\":\"text/html\"}],\"body\":\"PGh0bWw+PC9odG1sPg==\"}" "$sid"
            ;;
        *'"method":"Page.loadEventFired"'*) loaded=true ;;
    esac
    case "$msg" in
        *'"method":"Target.attachedToTarget"'*|*'"method":"Target.detachedFromTarget"'*|*'"method":"Network.'*|*'"method":"DOMStorage.'*|*'"method":"Runtime.consoleAPICalled"'*)
            printf '%s\n' "$msg" >> "$work/$phase"
            ;;
    esac
}

call() {
    local method=$1 params='{}' session=$tab want msg
    if (( $# >= 2 )); then params=$2; fi
    if (( $# >= 3 )); then session=$3; fi
    send_command "$method" "$params" "$session"
    want=$serial
    local deadline=$((SECONDS+125))
    while (( SECONDS < deadline )) && IFS= read -r -t "$((deadline-SECONDS+1))" -d '' msg <&8; do
        case "$msg" in
            '{"id":'*)
                if [[ $msg == *'"error":{'* ]] && jq -e '.error' >/dev/null <<<"$msg"; then
                    jq -r '.error.message' <<<"$msg" >&2
                    exit 2
                fi
                if [[ $msg == '{"id":'"$want"','* ]]; then
                    result=$(jq -ce 'if .result.exceptionDetails then error(.result.exceptionDetails.exception.description) else .result end' <<<"$msg")
                    return 0
                fi
                ;;
            *) observe_event ;;
        esac
    done
    echo "UNKNOWN: timed out waiting for $method" >&2
    exit 2
}

evaluate() {
    call Runtime.evaluate "$(jq -cn --arg script "$1" '{expression:$script,returnByValue:true,awaitPromise:true}')"
    value=$(jq -c '.result.value' <<<"$result")
}

navigate() {
    loaded=false
    call Page.navigate "{\"url\":\"$1\"}"
    wait_document "$1"
}

wait_document() {
    local deadline=$((SECONDS+45))
    until [[ $loaded == true ]]; do
        if (( SECONDS > deadline )); then echo 'Navigation timed out' >&2; exit 2; fi
        call Page.getFrameTree
        sleep 0.05
    done
    evaluate 'location.href'
    [[ $value == "\"$1\"" ]] || { echo 'Destination changed' >&2; exit 2; }
}

stop_observer() {
    if [[ -n $pid ]]; then
        send_command Browser.close '{}' '' || true
        local i=0
        while kill -0 "$pid" 2>/dev/null && (( i < 60 )); do sleep 0.1; i=$((i+1)); done
        if kill -0 "$pid" 2>/dev/null; then kill "$pid" || true; fi
        wait "$pid" 2>/dev/null || true
        pid=''
    fi
    if [[ -n $work && $work == "$base"/ganymede.???????? && -d $work ]]; then
        rm -rf -- "$work"
    fi
}
