# IT Asset Inventory: Snipe-IT + PowerShell CIM Inventory

An IT asset management system for a small manufacturer: **Snipe-IT** in Docker tracks every computer, laptop, tablet and printer (who has it, where it is, warranty, status), and a **PowerShell inventory script** collects real hardware details from the domain's computers over CIM/WinRM and keeps Snipe-IT up to date through its REST API. It runs on the Bayview Precision Fabrication lab built in [Help Desk-in-a-Box](https://github.com/ericmignardi/helpdesk-in-a-box).

> **Status:** ✅ Complete. Build steps are in [RUNBOOK.md](RUNBOOK.md), asset tickets in [TICKETS.md](TICKETS.md), and the script brief for Claude Code in [KICKOFF-PROMPT.md](KICKOFF-PROMPT.md).
> **Lab, not production:** evaluation licences, fictional company, fictional hardware records.

---

## Scenario

**Bayview Precision Fabrication Ltd.** (fictional, Hamilton, ON, ~25 staff) has office PCs, shop-floor kiosks, a rugged tablet, a Zebra label printer at the shipping dock and a leased copier. Nobody knows exactly what's where: the "inventory" is an old spreadsheet. As the one-person IT team, I set up Snipe-IT as the single source of truth, imported the fleet, linked assets to staff, and wrote a script that reads the actual hardware from each domain computer so the records can't drift.

## What this lab demonstrates

| Area | What I built or did |
|---|---|
| Asset management | Snipe-IT with locations, categories, manufacturers, models, status labels, depreciation, suppliers and custom fields |
| Lifecycle | Check-out to staff, check-in at offboarding, wipe before reuse, lost/stolen with account lockdown (retirement and disposal written up as a stretch ticket) |
| Data import | Fleet imported from CSV; staff imported from an Active Directory export, after auditing AD and fixing three data-quality problems at the source |
| Remote management | WinRM enabled on workstations through Group Policy, limited to the domain controller by firewall scope (and proved with a blocked connection from another host) |
| Scripting | PowerShell module that collects hardware details with CIM (serial, CPU, RAM, disk, OS, uptime, IP), keeps going when a computer is offline, and exports CSV. 48 Pester unit tests with every CIM, AD and API call mocked; PSScriptAnalyzer clean |
| API integration | The same module creates or updates assets in Snipe-IT through its REST API (matched by serial number), flags serial/name conflicts instead of creating duplicates, and supports `-WhatIf`. Runs as a least-privilege service account with a DPAPI-encrypted token |
| Troubleshooting | Traced an HTTP 403 with correct permissions to a regression in Snipe-IT v8.8.4 and applied a minimal, documented hotfix |
| Containers | Snipe-IT + MariaDB with Docker Compose, listening only on the lab network |
| Ticket work | 5 asset tickets: new-hire laptop, return at offboarding, slow PC diagnosed from inventory data, lost laptop, script-detected serial mismatch (plus 3 stretch tickets) |

## Topology

```mermaid
flowchart LR
  subgraph HOST["Laptop: Windows 11 Home (host)"]
    subgraph DOCKER["Docker Desktop"]
      OST["osTicket<br/>10.10.10.1:8080"]
      SNIPE["Snipe-IT<br/>10.10.10.1:8081"]
      SDB[("MariaDB<br/>(Snipe-IT)")]
    end
    subgraph NAT["VMware NAT network (VMnet8) 10.10.10.0/24"]
      DC["DC01<br/>runs the inventory script"]
      CL["CLIENT01<br/>WinRM via GPO"]
    end
  end
  SNIPE --> SDB
  DC -- "CIM over WinRM (5985)" --> CL
  DC -- "CIM (local)" --> DC
  DC -- "REST API (HTTP 8081)<br/>create/update by serial" --> SNIPE
```

## Environment

| Machine | Role in this project |
|---|---|
| DC01 (10.10.10.10) | Runs the inventory script; source of the AD user export; manages CLIENT01 over WinRM |
| CLIENT01 (DHCP) | Inventoried workstation; staff browser for Snipe-IT's user view |
| Snipe-IT stack | Docker on the host: `snipe/snipe-it:v8.8.4` (pinned) + `mariadb:11.4`, bound to `10.10.10.1:8081` (lab adapter only) |
| osTicket stack | Unchanged from Help Desk-in-a-Box; asset tickets are logged there |

## Snipe-IT setup

- **Asset tags:** `BPF-0001` onward (auto-increment). `BPF` = Bayview Precision Fabrication, so tags never get confused with ticket numbers (`BAY-0xx`).
- **Locations:** Office, Shop Floor, Shipping Dock, Server Room
- **Status labels:** Ready to Deploy · Deployed · In Repair · Lost/Stolen · Retired
- **Custom fieldset "Computer Inventory":** CPU, RAM (GB), Disk (GB), Free disk (GB), OS, OS build, IP address, Last boot, Last inventory
- **Accounts:** local `snipeadmin` (Super User, break-glass), `svc-inventory-api` (API only: assets view/create/edit), and staff records imported from AD (no login)

## Tickets worked

Full write-ups in [TICKETS.md](TICKETS.md).

| # | Ticket | Skills | Status |
|---|---|---|---|
| AST-001 | Laptop for a new hire | Check-out, asset labels, linking to the onboarding ticket | ✅ |
| AST-002 | Equipment return at offboarding | Check-in, data-wipe step, status change | ✅ |
| AST-003 | "My computer is really slow" | Using inventory data (RAM, disk, uptime) to diagnose | ✅ |
| AST-004 | Laptop left on the GO train | Lost/stolen process, account security, audit trail | ✅ |
| AST-006 | Inventory script found a mismatch | Data quality, serial-number matching, avoiding duplicates | ✅ |

**Stretch tickets** (written, not yet worked): AST-005 Production equipment list (reports, warranty) · AST-007 Retire an old PC (disposal, data destruction) · AST-008 One more CAD licence (licence compliance).

## Screenshots

**The fleet in Snipe-IT:** 12 imported assets with tags, models, statuses and who has each one.
![Snipe-IT asset list](screenshots/p3-03-assets-list.png)

**Custom fields the script fills in:** each field's DB column name goes into the config file.
![Computer Inventory custom fields](screenshots/p2-03-custom-fields.png)

**WinRM locked down to DC01:** from the host, CLIENT01's WinRM port refuses the connection, because the GPO firewall rule only admits `10.10.10.10`.
![Blocked WinRM connection from the host](screenshots/p4-03-restriction-test.png)

**`Get-BayviewInventory`:** CIM inventory of CLIENT01 (over WinRM) and DC01 (local, no session).
![Inventory table](screenshots/p5-01-inventory-table.png)

**An offline computer doesn't stop the run:** CLIENT01 is reported Unreachable with the reason, and DC01 is still inventoried.
![Unreachable computer](screenshots/p5-02-unreachable.png)

**Dry run before changing anything:** `Sync-BayviewSnipeAsset -WhatIf` shows what it would create.
![WhatIf output](screenshots/p6-01-whatif.png)

**The result in Snipe-IT:** DC01's asset created by the service account, with every inventory field filled in.
![DC01 asset with custom fields](screenshots/p6-03-custom-fields-filled.png)

**AST-003, diagnosis from data:** uptime and disk ruled out, memory at 85% of 4 GB confirmed.
![Remote memory and disk check](screenshots/ast003-03-remote-check.png)

**AST-006, the script refuses to create a duplicate:** a mistyped serial in Snipe-IT produces a Conflict that names both serials and changes nothing.
![Serial conflict](screenshots/ast006-01-conflict.png)

All screenshots, including every ticket's, are in [screenshots/](screenshots/).

## Lessons learned

- **Check the source data before you import it.** Reviewing AD before exporting users turned up three problems: template accounts sitting in the Users OU, Tom's department not matching the department template, and one template whose logon name had a hyphen instead of an underscore, so it slipped past my filter. I fixed them in AD rather than in the CSV, so the next export is right too.
- **Know which control actually enforces a restriction.** I set WinRM's GPO "IPv4 filter" to DC01's address, thinking it limited who could connect. It actually sets the addresses the *client* listens on, so CLIENT01 stopped listening completely (`ListeningOn = null`). The real restriction is the firewall rule's remote-IP scope, and I proved it with a connection from the host that's refused.
- **Check a secret without revealing it.** The API token silently saved as one character, because Ctrl+V doesn't paste into a `Read-Host -AsSecureString` prompt in the Windows PowerShell console. Checking the SecureString's length and making one read-only API call caught it before anything relied on it.
- **When the permissions look right, read the actual error.** The API returned 403 even though the account's permissions were correct. Windows PowerShell 5.1 was hiding the response body. Once I got it, I traced the 403 to a regression in Snipe-IT v8.8.4 (a check reading a database column that no longer exists) and confirmed it inside the container. I checked that a database-only workaround *wouldn't* work before choosing a one-line hotfix, with the version pinned and instructions for when to remove it.
- **Automation should stop when the data is ambiguous.** When a serial isn't found but the name is, the sync reports a Conflict instead of creating a second CLIENT01. AST-006 showed why: one typo would otherwise have split an asset's history across two records. `-WhatIf` first, then the real run.
- **Diagnose with data before replacing hardware.** For "can I get a new PC?", the inventory data plus one remote query ruled out uptime and disk and pointed to RAM, so the recommendation was a 4 → 8 GB upgrade instead of a new PC.
- **Check the record after every change.** Snipe-IT keeps the status label you had at check-out unless you change it, and an asset takes its user's location *at the time of check-out*. Checking the asset after each ticket caught both. Writing the tests also caught mistakes in my own mocks before they could hide real bugs.

## Limitations and honest notes

- **Lab only.** The fleet beyond DC01 and CLIENT01 is fictional data imported from CSV; only the two VMs are inventoried live. In AST-003, CLIENT01 stands in for Sarah's PC.
- **Break-glass account used for ticket work.** As a lab shortcut, the Snipe-IT steps of the tickets were done as `snipeadmin`. In production, each technician would have a named Admin account and the Super User would stay unused, so every change is attributable.
- **VMware serial numbers** look like `VMware-56 4d ...`. Real hardware reports the manufacturer's serial, which is what makes serial matching reliable.
- **No email:** Snipe-IT can email check-out receipts and EULAs, but the lab has no mail server.
- **HTTP, not HTTPS,** on an isolated lab network. Production would put Snipe-IT behind HTTPS before sending API tokens over the network.
- **Local hotfix for a Snipe-IT bug.** v8.8.4 rejects every personal API token with a 403 ("scoped for MCP use only") because a new check reads a database column that its login library (Laravel Passport 13) removed. I traced it inside the container and applied a one-line fix, mounted read-only through `docker-compose.override.yml`, with the version pinned to v8.8.4. It must be removed before upgrading; details in [RUNBOOK Phase 6](RUNBOOK.md#known-issue-snipe-it-v884-rejects-every-personal-api-token-403).
- **Least-privilege API account.** The sync runs as `svc-inventory-api` (assets view/create/edit only), with its token DPAPI-encrypted on DC01 for one Windows account, so every change it makes is attributed to the service account in Snipe-IT's history.
- **AI assistance:** the inventory/sync PowerShell module, the Snipe-IT hotfix and this documentation were built with Claude Code from my plan, and I reviewed and tested them. All Snipe-IT, Docker, GPO and WinRM configuration was done by hand following the runbook.

## Repo structure

```
├── README.md            ← you are here
├── RUNBOOK.md           ← step-by-step build plan with checkboxes
├── TICKETS.md           ← 5 asset tickets (+3 stretch) and write-ups
├── KICKOFF-PROMPT.md    ← brief for the PowerShell module (Claude Code)
├── docker-compose.yml   ← Snipe-IT + MariaDB
├── docker-compose.override.yml ← mounts the v8.8.4 API hotfix (remove before upgrading)
├── patches/             ← the one-line Snipe-IT hotfix
├── .env.example         ← copy to .env (never committed)
├── config/              ← script settings (Snipe-IT URL, model/status/field IDs)
├── samples/             ← fictional fleet CSV for import
├── src/                 ← BayviewInventory module (built in RUNBOOK Phase 5–6)
├── tests/               ← Pester tests (48, all CIM/AD/API calls mocked)
└── screenshots/
```
