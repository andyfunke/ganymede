# Atlas field record · 29 December 2026 UTC

**All 29 checks passed on [live Atlas](https://atlas.staticdomains.app/) in each run.** The [previous mission](https://github.com/andyfunke/ganymede/blob/dac4de453ea1228e7b9c971f0461daf34b533f65/VALIDATION.md) recorded a blocked Cloudflare request. No third-party attempt appeared in these trials.

| Mission | Browser | Controls | Atlas | Erase | Channels |
| --- | --- | --- | --- | --- | --- |
| [Windows PowerShell 7](evidence/win.json) | Chrome 159.0.8154.113 | 13/13 | 16/16 | PASS | PASS |
| [Bash on Ubuntu under WSL](evidence/bash.json) | HeadlessChrome 159.0.8154.112 | 13/13 | 16/16 | PASS | PASS |
| [Zsh 5.9 on Ubuntu under WSL](evidence/zsh.json) | HeadlessChrome 159.0.8154.112 | 13/13 | 16/16 | PASS | PASS |

All nine requests returned 200. They were the initial document, seven same-origin assets and the reload after erasure. Six came from the worker. Each trial had zero offline requests, marker matches, Atlas channel events, blocked requests or failed loads. Each temporary profile was removed.

## Trace and challenges

The [contract](PLAN.md) binds obligation ganymede:81c16d338c2b82fef243 to [Atlas Control](https://github.com/andyfunke/atlas/commit/7de7c877f51f574a6618604d41b98bb5561eb5a0). Tested tree e46b54a7fe5a6591a0e3de296c1a295d1e343316 precedes only this ledger.

* Controls and delivery. Chrome reported four marked starts on loopback port 1. The page and worker each initiated WebSocket and WebTransport. See channelControls and requests. These controls qualify creation events. No handshake or frame delivery is required.
* Play and persistence. Compare onlineWitness and offlineWitness for distinct program identities, then inspect after and reset for the two inventories. The prior program was replaced by the offline fixture before erasure.
* Erasure. See erasure for the populated UI, cancellation, confirmation, worker detachment and clean document. Removal events covered real Atlas history and both seeded keys. An unrelated session value survived. Atlas recreated its fresh history key.
* Discrimination. The original live report failed the new oracle at controlSocket. Each final report passed and each of 23 altered copies was rejected, including missing deletion evidence and an unexpected asset query. Run pwsh -File tests/accept.ps1 with each evidence path to repeat the challenge.

The [coverage limits](LIMITATIONS.md) apply. Native macOS remains untested. These runs do not attest to physical memory wiping, other processes, unobserved protocols or future visits.

## SHA-256 receipts

The JSON files retain each mission result with normalized indentation.

~~~text
b8220ea8498da9233d453506bd61869c103b84e86aa9c5010e53e590414a31f4  PLAN.md
52a876ef2ef631683b0b6275b10a8cd2e7b152efe0b4acd92616319cbb728dd0  tests/accept.ps1
741b96312b8baf9e23e2e2ba0d7327fdd2af49c69096348b2716e6f078e66f61  evidence/win.json
af0e18532f7160de2dab65abf4d1b073d7a7ec50b1b4b56a69243d90325ed1ee  evidence/bash.json
68da64baebaef5bc6bfb42342403319afd0f8c2e1c81b8ddb5dd7129026e2461  evidence/zsh.json
~~~
