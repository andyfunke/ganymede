# Ganymede

**What leaves your browser when you drop a program onto [Atlas](https://atlas.staticdomains.app/)?**

Ganymede opens a clean browser, hands Atlas an imaginary program and watches what happens. It starts listening before visiting Atlas. It keeps listening while the first Patron runs. Then it disconnects the page and hands Atlas a second, different program.

You can read the experiment before running it. Start with the [Windows mission](ganymede.ps1), [Mac and Linux mission](shell/mission.sh), or the [browser actions](browser/play.js). Ganymede and Atlas have the same author. Ganymede runs outside Atlas, on your computer. You can change the expectations and repeat the experiment.

## Run it

[Download the repository](https://github.com/andyfunke/ganymede/archive/refs/heads/main.zip) and extract it. Keep the files together. Open a terminal in the extracted folder. No Python, Node, Playwright, Atlas checkout, browser extension, AI or account is required.

### Windows • PowerShell 7 and Chrome

```powershell
./ganymede.ps1 controls
./ganymede.ps1 atlas -Verbose
./ganymede.ps1 atlas -ReportPath my-report.json
```

Use a shell whose policy permits reviewed scripts. The launcher also looks for Edge. Validation used PowerShell 7 and Chrome.

### macOS • Zsh, Chrome and jq

```sh
zsh ganymede.zsh controls
zsh ganymede.zsh atlas --verbose
zsh ganymede.zsh atlas --json > my-report.json
```

### Linux • Bash, Chrome or Chromium and jq

```sh
bash ganymede.sh controls
bash ganymede.sh atlas --verbose
bash ganymede.sh atlas --json > my-report.json
```

The Unix shells share a reader for the browser's JSON messages. Check for it with `jq --version`. Set `CHROME` to an absolute browser executable path to override discovery. Run inside a working desktop session. In headless Ubuntu, `dbus-run-session -- bash ganymede.sh atlas` can provide the desktop bus used by the browser's temporary profile.

Try **atlas explain** to read the plan without opening a browser. Use **atlas network**, **atlas storage**, **atlas offline** or **atlas erase** to focus the printed checks. Each view preserves the complete experiment and overall exit code. Use `-Visible` or `--visible` to watch in a regular Chrome build. JSON always contains the full report. PowerShell refuses to overwrite an existing report. Use a fresh filename for shell redirection too.

## How to read a finding

| Result | Meaning |
| --- | --- |
| PASS | The stated test saw the expected evidence. |
| FAIL | The observation contradicted the test. Inspect the individual finding. |
| UNKNOWN | Coverage was missing or the mission was interrupted. |
| NOT RUN | This step was unavailable or never reached. |

Exit **0** means all requested checks passed. **1** means a violation or a failed control. **2** means incomplete observation. A launcher or dependency error without a report is an incomplete investigation. A failure outranks open checks. **A failed delivery check alone does not mean your source was sent anywhere.** Look for a blocked attempt, response status and marker evidence separately.

For example, a third-party script attempt counts against the strict delivery rule even when the browser blocks it. Look at the request's `blocked` field. The `markers` check asks whether either unique token occurred in the observed network events. The `offlineSilence` check asks whether the browser reported any new requests during the offline exercise.

**Channels** passes only after Chrome reports four deliberate connection attempts in the control, covering WebSocket and WebTransport from both a page and a worker. Ganymede then expects silence from Atlas on those channels. Missing positive evidence leaves coverage UNKNOWN.

**Erase** opens the real Atlas menu after the offline exercise. It checks the loaded program, worlds, bank and moves, cancels deletion once, then confirms. It follows the reload, checks worker detachment and storage removals, and looks for both programs again. The unrelated session marker must survive. Only the disposable test tab is erased.

## Follow the evidence

1. [Qualify the observer](browser/control.js). A simulated site submits a marked POST, exercises a worker, sets a cookie, creates a database, writes and deletes a value and deliberately leaves another behind. Its HTML and POST response are supplied locally through the browser protocol. A final disconnected request must produce the browser's offline error.
2. [Inspect the permitted paths](assets.txt). The initial page, seven exact same-origin asset paths and the document reload triggered by erasure are allowed. The worker version is pinned. The reference hashes describe the source release. Runtime checks compare destinations and request shape. They do not authenticate downloaded bytes.
3. [Read the actual interactions](browser/play.js). Drop a uniquely named file, select a real knot, inspect its Janus packet and cast. Repeat disconnected with a new name. Decode, reconstruct a Python function, carry its text into TestGen, inspect a mutation and bank a geometry on Orbit 48.
4. [Prepare erasure](browser/erase.js), [confirm](browser/confirm.js) and [check the new document](browser/after.js). [Inspect storage](browser/storage.js). Look at the before and after inventories and the stream of local storage changes. Session storage is expected.
5. Compare the observations with the [PowerShell checks](ganymede.ps1) or [Unix checks](shell/observations.jq). The transport is in [observe.ps1](observe.ps1) and [observe.sh](shell/observe.sh).

Read the [coverage limits](LIMITATIONS.md), [mission contract](PLAN.md) and [validation ledger](VALIDATION.md). The report checker in [tests/accept.ps1](tests/accept.ps1) exercises its own counterexamples without a browser. Pass a report path to check evidence against the pinned Atlas release. It requires a successful mission and challenges that report with deliberately broken copies.
