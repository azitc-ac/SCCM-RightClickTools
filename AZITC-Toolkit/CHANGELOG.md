# Changelog - AZITC Toolkit

## 2026-12-26 - errors say what to do next

- Every error box ends with a next step: script not approved, missing permission, device not
  reachable, unknown device, untrusted certificate, site server not reachable.
- The note about scripts that are not ready says who has to approve them and where.
- Short column names (Scope, Arch, Quiet, Superseded and others) have a tooltip.

To do: run `update.ps1`. The client scripts are unchanged, no new approval needed.

## 2026-12-22 - Software tab: deadline correct across a daylight saving change

- The **Deadline (UTC)** column of the Software tab was one hour off when the deadline and the
  day it was read lay on different sides of a daylight saving change (a March deadline read in
  September). `AZITC-TK-Software-Get.ps1` now converts it the way the troubleshooter does:
  the ClientSDK digits are UTC plus the device's offset on the day they are read.

All eight client Run Scripts change, so their hashes change: the scripts need approving again.

To do: run `update.ps1`, then approve the eight `AZITC-TK-` scripts again.

## 2026-11-13 - boolean Run Script parameters travel as 1/0

`New-TKScriptContent` now sends a `System.Boolean` parameter as `1` / `0`, the way the console
writes it. With `True` / `False` the site refused to start the script (HTTP 500). No toolkit
script has a boolean parameter, so the toolkit itself was not affected.

Nothing to do.

## 2026-10-23 - A failed run of an Available deployment is not "consistent"

- An Available deployment whose last run ended with a success exit code but `detection after:
  not discovered` (0x87D00324) was reported as *consistent*. It is now reported as a failure,
  with the note that an Available deployment does not retry by itself and that the Add/Remove
  Programs entry shown names the key the detection rule should look for. A failed enforcement
  result older than the log window is mentioned as well.
- When the detection is true now, the client says not installed and the last run ended with an
  exit code outside the deployment type's success codes, the verdict says so directly: the client
  recorded a failure although the product is on the device, it does not run the detection after
  an exit it counts as failure, and the state corrects itself at the next evaluation. The
  attempts list reads `after: not evaluated` in that case.
- Times: deadlines and other ClientSDK times were off by the difference between today's UTC
  offset and the one of the date (a March deadline read in September). Fixed; the header's
  deadline is the earliest required assignment's. Every time in the report is now the device's
  time, and header line 2 names the zone.
- Repeated ServiceWindowManager line groups are written once with a count and time span; the
  same maintenance window arriving through two collections is one line.
- An application the client does not know no longer stops the report with an error.
- `Install-AZITCTKConsoleExtension.ps1` asks for elevation itself (UAC prompt) instead of
  refusing to run in a normal window; `update.ps1` no longer needs an elevated window. Started
  from Explorer, `update.ps1` waits for Enter at the end, also after an error.

To do: run `update.ps1`.

## 2026-09-15 - Troubleshoot: the detection, evaluated on the device, and the attempts that led here

New **Troubleshoot** button beside Install / Uninstall / Repair in the ConfigMgr applications
grid. It answers why an application is not where the deployment wants it, from data the client
keeps locally:

- the deployments in the client's policy; per deployment type the detection method, evaluated
  on the device clause by clause (file, folder, registry with the 32/64-bit view the clause
  names, MSI), or the detection script run the way the client runs it;
- the install command and its exit codes, the last enforcement result, the requirement rules
  with their last result, the content state and what the content logs say about it;
- every enforcement attempt of the last days with exit code and the detection afterwards, the
  detection results, the last application deployment evaluation cycle and its schedule, and the
  matching Add/Remove Programs entries;
- the upcoming maintenance windows and the client's execution queue: the verdicts name the next
  window that gates applications, whether the deployment type's maximum run time fits into it
  and whether the deployment ignores windows.

Verdicts in causal order: what the client is doing now first, then the last attempt, then "no
attempt" against the deadline. The top verdict is shown in the status bar. An application
installed with an older revision (Software Center's *Update available*) counts as reached.

Also new:

- Console action on the Device Collections node and its folders: **AZITC: Application
  compliance report** opens the reporting point's compliance report in a report viewer window;
  `-ReportInBrowser` opens the web portal instead. Report and folder are installer parameters.
- Logs tab: the PSADT folder and the logs the troubleshooter reads are in the list; the PSADT
  files are listed on the first visit, newest first.
- `update.ps1` downloads the current version from GitHub without git, publishes the Run
  Scripts and installs the console extension. `-NoDeploy` only replaces the files.

Not evaluated: VBScript/JScript detection scripts (shown, not run) and setting types other than
file, folder, MSI and registry. Client error codes are shown as hex.

To do: run `update.ps1`, then restart the console.

## 2026-09-14 (evening) - the grid says what it means, not what the class calls it

The ConfigMgr applications grid shows what a state means: **Target reached** (OK / Pending /
Failed / offered / not targeted, coloured), **On the device**, **Deployment** and **Status** in
words; each cell keeps the raw value in its tooltip. The match column reads
`7-Zip - 26.02 (required, installed)`.

Nothing to do beyond the update.

## 2026-09-14 (afternoon) - orphaned entries, and the exit code that never arrived

- Add/Remove Programs entries whose product is gone (MSI product unknown to Windows Installer,
  or uninstaller missing) are recognised as orphaned. New button **Remove orphaned entry**:
  saves the key's values to the toolkit log folder, deletes the key and optionally triggers the
  deployment evaluation, so a required deployment can install again. Refused for per-user
  entries and for entries that are not orphaned.
- The window shows the exit code a client script meant, also where the Run Scripts status in
  the console shows 0.
- Publishing updates a script whose parameters changed (same GUID, version + 1).

To do: run `update.ps1`.

## 2026-09-14 - the provider is found, not typed; "HTTP 0" says why

`-SmsProvider` is optional: the provider is taken from the console's connection history, the
site server identity or `SMS_ProviderLocation`, and probed. A provider that does not answer is
reported with the reason (name not in DNS, port 443 closed, certificate rejected, 401, no
AdminService) instead of "HTTP 0".

Nothing to do.

## 2026-09-11 (late) - Step 4: CM application actions, client overview, services / processes / cache

First release.

- The window: Software (ARP) with search, sort, Inspect / Uninstall / Uninstall + re-evaluate /
  Repair and the ConfigMgr applications of the device with Install / Uninstall / Repair; Logs
  (tail of a client log, list the files of a log folder); Client (overview, pending reboot,
  services, processes, cache, client notifications and actions).
- The console action for the Devices node and a collection's member view, and the installer
  (`-Uninstall` to remove).
- Every client script writes one CMTrace-format line per run to
  `<client log folder>\AZITC-Toolkit\AZITC-Toolkit.log`, rotated at 2 MB.

To do: see `README.md`, "Deploying to a site".
