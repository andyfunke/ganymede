# Atlas field record

**Ganymede detected a delivery violation.** On the [public site](https://atlas.staticdomains.app/) Chrome recorded an attempted third-party Cloudflare script load. It reported the block reason as `csp` and supplied no successful response for that attempt. The strict rule permits only the Atlas page and the pinned asset paths. The attempt occurred during delivery before program import.

| Observed run | Browser | Control checks | Application findings |
| --- | --- | --- | --- |
| [PowerShell 7.7 on Windows](evidence/win.json) | Chrome 159.0.8154.113 | 9 passed | 13 passed, 1 failed, 1 unknown, 1 not run |
| [Bash on Ubuntu under WSL](evidence/bash.json) | HeadlessChrome 159.0.8154.112 | 9 passed | Same |
| [Zsh 5.9 on Ubuntu under WSL](evidence/zsh.json) | HeadlessChrome 159.0.8154.112 | 9 passed | Same |

Each run recorded nine request events, including six worker events. There were eight 200 responses, no literal fixture matches and zero page or worker requests during offline play. These runs do not establish the absence of leaks outside the measured channels. The exit code was 1 in each case. See [coverage limits](LIMITATIONS.md).

Read the request entries in order, then compare onlineWitness and offlineWitness against the two different fixture IDs. The probes used actual declarations, a decoder result and a reconstruction consumed by a mutation generator. Every temporary profile reported cleanup. The controls had deliberately left a record in their own isolated origin. No probe erased a user's Atlas session.

## Reproduction

Run the commands in the [README](README.md) with a working desktop session. The Linux runs used dbus-run-session. Both scripts are supported by evidence on Linux. Apple OS execution remains open. The installed Windows PowerShell 5.1 policy disabled scripts. It was left unchanged. PowerShell 7 ran the full suite.

Run `./tests/accept.ps1` for the counterexamples, then `./tests/accept.ps1 evidence/win.json` for a captured run. Repeat for the other two files. The independent report predicates predate the probe, but tests and implementation share authorship. This is a self-challenge. A valid report of a violation is a successful test of the instrument.

## Correspondence ledger

Root ganymede:eb1a4c98282c61b46ce6 (ecta:v1, ganymede, obligation, atlas/privacy). Identity eb1a4c98282c61b46ce65e1e28105901636bd381436999973bf25c0fe99efc6b. The [genesis contract](PLAN.md) records the source, scope, parent and exclusions. The tested Git tree before adding this ledger is `9392c148ef249e53ed51f43b546e5add868c6d05`. The committed tree adds this file only.

| Promise in PLAN.md | Producer and consumer | Witness in each report |
| --- | --- | --- |
| 1, 2 | observe.ps1 or shell/observe.sh → browser/control.js → shell predicates | checks.control*, workerAssets |
| 3 | assets.txt and browser request events → delivery classifier | requests, responses, blocked |
| 4, 5 | browser/play.js → actual Atlas import, knot and Janus | online, onlineWitness |
| 6 | network override → second drop → decoder and CodeGen → TestGen → Harmony | offline, offlineWitness, checks.offlineSilence |
| 7 | DOM events and browser/storage.js → final inventory | before, after, writes, cookieCount |
| 8 | Missing erase action → deferred until Atlas provides it | checks.erase, cleanup |
| 9 | ganymede.ps1 or shell/observations.jq and shell/mission.sh → tests/accept.ps1 | checks, verdict |

Raw SHA-256 receipts for the frozen plan, frozen oracle and published JSON representations follow. Runner JSON was re-indented and sorted for publication.

```text
843f15e5c1faee9e1f5d4316b815c4772a8f573aa1d924c867766180072340c5  PLAN.md
b8e0bcab275d7a4bd906d05febf0b95ba8ec4c5971db5fa2e131c085e80a6bec  tests/accept.ps1
3e40226d20209e90c8774d7bb0ae9f924b5b58c86d78642de472dab95d23a4b5  evidence/win.json
30819171f3e5e56b160e3c01b9e6eee452ea298ea90bcd324d0b0c162c8d034a  evidence/bash.json
bdedfeecf4b53b41f1e744bf547f58f994c66cb98a57c2b3914e9e6e73f23059  evidence/zsh.json
```

### Challenges and disposition

* Triple Hecate expansion covered all nine joins. Research bound the Atlas selectors and worker. Logical inference separated an attempted load from successful transfer. Interpolation supplied the missing synthetic controls. Evaluation compared actual browser events. Adjudication retained the adverse finding. Synthesis produced this reusable mission. No authorized reduction or Atlas changes.
* Megistus lowering tested six adverse reports. Removing the navigation, removing worker attribution, stale offline identity, missing decoder evidence, erased-state overclaim and false cleanup all failed at the oracle. The legal report passed. Runtime trials rejected Fetch interception and page-level network commands directly on Chrome worker targets. The repair observes the worker and uses a local data URL witness. A Linux cookie-store stall was isolated by reproducing it outside Ganymede and rerunning with a working session bus.
* Necessity depends on observation before navigation and two distinguishable programs. Sufficiency is demonstrated for the reported desktop trials. Discrimination is exercised by control events and the six counterexamples. Composition is witnessed by source-bound UI results. Reconstruction uses the frozen files and the ID-to-result checks. Closure applies to the tested probe, with open application and platform coverage.
* BOUNDED_HANDOFF. The script patch is complete for the exercised environments. Socket qualification, native macOS, Atlas erasure, byte-level delivery authentication and observation beyond teardown remain open. Re-run after any change to the browser, asset paths, selectors, network controls or hosting. No claim of product-wide privacy certification.
