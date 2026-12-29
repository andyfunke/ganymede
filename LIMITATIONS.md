# What a run can establish

Use synthetic programs only. Ganymede opens a new disposable Chrome profile. It neither attaches to your ordinary browser nor reads your project. Run in a trusted local environment. A local process able to control Chrome or change the scripts can change the results.

## Coverage

* The shell subscribes before navigating to Atlas. It observes the controlled page and related targets reported through [Target auto-attachment](https://chromedevtools.github.io/devtools-protocol/tot/Target/#method-setAutoAttach). It enables [Network](https://chromedevtools.github.io/devtools-protocol/tot/Network/) before releasing a paused worker. The browser itself, unrelated tabs, OS services, DNS, other processes and physical network traffic are outside that boundary.
* The same control marker appears in a POST body, query, storage and a worker data URL. The worker trial proves that the observer receives a worker event. The source check counts literal fixture identifiers in observed Network messages. It cannot recognize every encoding, transformation, timing channel, truncated body or omission. The strict path, method and body check can catch unexpected traffic even without a marker. Permitted URLs do not rule out arbitrary information in headers.
* The channels check flags observed WebSocket or WebTransport starts and sent WebSocket frames. Silence is UNKNOWN because this release has no positive socket or WebTransport fixture. A policy-blocked request is recorded as an attempt. Do not infer successful transfer from an attempt.
* Page-level browser emulation is qualified by a deliberately failing fetch. The browser reports a network-disabled error during the control. The worker transport can reject its own offline override, so Ganymede watches worker traffic during the disconnected phase. It does not assert that every process on the machine is offline.
* The execution witness is a Python statement that would change a DOM attribute through the browser Python bridge. Only this effect is tested. The control writes the same kind of signal. Atlas can influence its own DOM, so UI results are behavioral evidence, not a defense against a malicious page.
* Storage covers [DOM storage events](https://chromedevtools.github.io/devtools-protocol/tot/DOMStorage/), snapshots of origin database names, local and session keys, Cache Storage names, service worker registrations and a final cookie inventory for the destination. Ganymede does not inspect every transient cookie or database write, individual database values, downloads, disk remnants, browser HTTP caches or process memory. No tests cover optional MCP, an external AI provider or hosting logs.
* The snapshot ends after the last exercise, a short settling interval and storage inspection. Activity during later idle time, process teardown and future visits is unmeasured. If Atlas adds an erase control, the current mission can at most flag its presence. Population, UI erasure, worker teardown, reload and restoration still need a dedicated trial.

## Local effects

PowerShell uses a random loopback debugging port belonging to a new profile. Unix uses two private FIFOs, a browser log and temporary protocol events under a private temporary directory. The shell removes that directory after the run. A crash, forced termination or OS failure may leave temporary files. Windows and Unix both launch the installed browser, which can have independent background behavior. Close other test sessions before attributing OS-level traffic.

Reports contain synthetic identifiers, observed resource locations and browser information. Review reports before sharing. Ganymede has no report upload operation. Review the exact script revision and keep it with the report.
