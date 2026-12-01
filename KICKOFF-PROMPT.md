# Claude Code kickoff prompt (RUNBOOK Phases 5–6)

Do Phases 0–4 of the runbook by hand first. Then open this folder in VS Code, start Claude Code, paste the prompt below, and build **one phase at a time**.

---

```text
You're helping me build a PowerShell module called BayviewInventory for my IT support portfolio.
Read README.md, RUNBOOK.md (especially Phases 5 and 6), TICKETS.md (AST-006 matters for the
sync logic) and config/BayviewInventory.config.psd1 before writing anything.

Context
- A home-lab Windows domain (bayview.internal) for a fictional Hamilton manufacturer, built by hand
  in my Help Desk-in-a-Box project. Snipe-IT runs in Docker at http://10.10.10.1:8081.
- The module RUNS on the domain controller DC01 (Windows Server 2025, Windows PowerShell 5.1,
  ActiveDirectory module available). It collects hardware details from DC01 itself and from
  CLIENT01 over CIM/WinRM, then syncs them to Snipe-IT through its REST API.
- It's DEVELOPED on my Windows 11 Home laptop, which has no AD module and no lab access, so unit
  tests must mock every CIM, AD and Invoke-RestMethod call.
- I'm an entry-level IT support candidate and must be able to explain every line in an interview.
  Prefer clear, plain code; explain your choices at the end of each phase.

Work rules
- Build ONE phase at a time (Phase 5, then Phase 6), stop, summarise, show me how to test it, and
  wait. Don't add features that aren't in the runbook; suggest them instead.
- Never call a real API or a real computer. Run Pester and PSScriptAnalyzer locally only.

Phase 5: Get-BayviewInventory
- Parameters: -ComputerName [string[]] (optional; otherwise computers from the AD search bases in
  config), -OutputPath (default from config), -PassThru.
- One New-CimSession per computer (WSMan; for the local computer, no session needed), always
  removed in a finally block.
- Collect: ComputerName, Status (OK / Unreachable), SerialNumber (Win32_BIOS), Manufacturer and
  Model (Win32_ComputerSystem), CPU name (Win32_Processor), RamGB (TotalPhysicalMemory, rounded to
  1 decimal), DiskGB and FreeDiskGB for C: (Win32_LogicalDisk DeviceID='C:'), OS caption and build
  (Win32_OperatingSystem), LastBoot (LastBootUpTime), IPv4 address of the IP-enabled adapter
  (Win32_NetworkAdapterConfiguration), InventoryTime.
- An unreachable computer produces a row with Status = Unreachable and the error message, and
  the run continues.
- Export to <OutputPath>\inventory-<yyyy-MM-dd>.csv (UTF8, no type information) and return the
  objects.

Phase 6: Sync-BayviewSnipeAsset
- Input: the objects from Get-BayviewInventory (pipeline) or -InventoryCsv path.
- Token: Import-Clixml from the config TokenPath (a SecureString), converted to plain text only
  in memory for the Authorization header. Never write it to output, logs or verbose messages.
- For each computer with Status = OK:
  1. GET /api/v1/hardware/byserial/{serial} (URL-encode the serial; VMware serials have spaces).
  2. Found exactly one: PATCH /api/v1/hardware/{id} with name and the custom fields from config.
  3. Found none: search by name (GET /api/v1/hardware?search=<name>). If an asset with the same
     name exists, DON'T create anything: return a Conflict result explaining the serial mismatch
     (see AST-006). If nothing exists, POST /api/v1/hardware with the default model, status,
     company and location IDs from config, the serial, the name and the custom fields (let
     Snipe-IT auto-generate the asset tag).
  4. Found more than one: return a Conflict result, change nothing.
- Snipe-IT can return HTTP 200 with "status":"error" in the body. Treat that as a failure and
  show its "messages".
- SupportsShouldProcess: -WhatIf shows each planned create/update and makes no POST/PATCH calls.
- Return one result object per computer: ComputerName, Serial, Action (Created / Updated /
  Conflict / Skipped / Failed), AssetId, AssetTag, Message.

Conventions
- Windows PowerShell 5.1 compatible (no ternary, no ?? or ?., no -Parallel, no PS7-only
  parameters). Invoke-RestMethod with -ContentType 'application/json' and
  ConvertTo-Json -Depth 5; headers Accept: application/json and Authorization: Bearer <token>.
- Module layout: src/BayviewInventory/BayviewInventory.psd1 + .psm1 dot-sourcing Public/ and
  Private/. Approved verbs, [CmdletBinding()], comment-based help with at least two examples.
- All URLs, IDs and field names come from the config file via a private Get-BayviewInventoryConfig.
- try/catch around every remote call with a clear message naming the computer and the step.
- Return objects; Write-Verbose for detail; no Write-Host for results.

Tests
- Pester 5 in tests/. Stub and mock Get-CimInstance, New-CimSession, Remove-CimSession,
  Get-ADComputer, Import-Clixml and Invoke-RestMethod.
- Cover: unreachable computer, local computer without a session, serial found -> PATCH, not found
  -> POST, name exists with different serial -> Conflict and no POST, multiple matches -> Conflict,
  "status":"error" body -> Failed, -WhatIf -> no POST/PATCH, token never appears in output.
- Invoke-ScriptAnalyzer -Path .\src -Recurse should report no errors.

Start with Phase 5 only.
```

---

## After each phase, ask Claude Code

- "Why do we close CIM sessions in `finally`?"
- "Walk me through what happens for a computer whose serial isn't in Snipe-IT but whose name is."
- "How is the API token protected at rest and in memory?"

Write the answers in your own words. That's your interview prep.
