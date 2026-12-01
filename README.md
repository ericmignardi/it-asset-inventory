# IT Asset Inventory: Snipe-IT + PowerShell CIM Inventory

An IT asset management system for a small manufacturer: **Snipe-IT** in Docker tracks every computer, laptop, tablet and printer (who has it, where it is, warranty, status), and a **PowerShell inventory script** collects real hardware details from the domain's computers over CIM/WinRM and keeps Snipe-IT up to date through its REST API. It runs on the Bayview Precision Fabrication lab built in [Help Desk-in-a-Box](https://github.com/ericmignardi/helpdesk-in-a-box).

> **Status:** 🚧 Planned. Build steps are in [RUNBOOK.md](RUNBOOK.md), asset tickets in [TICKETS.md](TICKETS.md), and the script brief for Claude Code in [KICKOFF-PROMPT.md](KICKOFF-PROMPT.md).
> **Lab, not production:** evaluation licences, fictional company, fictional hardware records.

---

## Scenario

**Bayview Precision Fabrication Ltd.** (fictional, Hamilton, ON, ~25 staff) has office PCs, shop-floor kiosks, a rugged tablet, a Zebra label printer at the shipping dock and a leased copier. Nobody knows exactly what's where: the "inventory" is an old spreadsheet. As the one-person IT team, I set up Snipe-IT as the single source of truth, imported the fleet, linked assets to staff, and wrote a script that reads the actual hardware from each domain computer so the records can't drift.

## What this lab demonstrates

| Area | What I built or did |
|---|---|
| Asset management | Snipe-IT with locations, categories, manufacturers, models, status labels, depreciation, suppliers and custom fields |
| Lifecycle | Check-out to staff, check-in at offboarding, repair, lost/stolen, retirement and disposal |
| Data import | Fleet imported from CSV; staff imported from an Active Directory export |
| Remote management | WinRM enabled on workstations through Group Policy, limited to the domain controller |
| Scripting | PowerShell module that collects hardware details with CIM (serial, CPU, RAM, disk, OS, uptime, IP) and exports CSV |
| API integration | The same module creates or updates assets in Snipe-IT through its REST API (matched by serial number), with `-WhatIf` |
| Containers | Snipe-IT + MariaDB with Docker Compose, listening only on the lab network |
| Ticket work | 8 asset-related tickets: equipment for new hires, returns, slow PC, lost laptop, audit, licences, retirement |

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
| Snipe-IT stack | Docker on the host: `snipe/snipe-it` + `mariadb:11.4`, bound to `10.10.10.1:8081` (lab adapter only) |
| osTicket stack | Unchanged from Help Desk-in-a-Box; asset tickets are logged there |

## Snipe-IT setup

- **Asset tags:** `BPF-0001` onward (auto-increment). `BPF` = Bayview Precision Fabrication, so tags never get confused with ticket numbers (`BAY-0xx`).
- **Locations:** Office, Shop Floor, Shipping Dock, Server Room
- **Status labels:** Ready to Deploy · Deployed · In Repair · Lost/Stolen · Retired
- **Custom fieldset "Computer Inventory":** CPU, RAM (GB), Disk (GB), Free disk (GB), OS, OS build, IP address, Last boot, Last inventory
- **Sign-in:** local `snipeadmin` account (break-glass) plus staff records imported from AD

## Tickets worked

Full write-ups in [TICKETS.md](TICKETS.md).

| # | Ticket | Skills |
|---|---|---|
| AST-001 | Laptop for a new hire | Check-out, asset labels, linking to the onboarding ticket |
| AST-002 | Equipment return at offboarding | Check-in, data-wipe step, status change |
| AST-003 | "My computer is really slow" | Using inventory data (RAM, disk, uptime) to diagnose |
| AST-004 | Laptop left on the GO train | Lost/stolen process, account security, audit trail |
| AST-005 | Manager wants a list of Production's equipment | Reports, warranty dates, export |
| AST-006 | Inventory script found a mismatch | Data quality, serial-number matching, avoiding duplicates |
| AST-007 | Retire an old PC | Disposal, data destruction record, AD clean-up |
| AST-008 | One more CAD licence, please | Licence seats, compliance, purchase approval |

## Screenshots

_To be added as phases are completed._

## Lessons learned

_To be written at the end of the project._

## Limitations and honest notes

- **Lab only.** The fleet beyond DC01 and CLIENT01 is fictional data imported from CSV; only the two VMs are inventoried live.
- **VMware serial numbers** look like `VMware-56 4d ...`. Real hardware reports the manufacturer's serial, which is what makes serial matching reliable.
- **No email:** Snipe-IT can email check-out receipts and EULAs, but the lab has no mail server.
- **HTTP, not HTTPS,** on an isolated lab network. Production would put Snipe-IT behind HTTPS before sending API tokens over the network.
- **AI assistance:** the inventory/sync PowerShell module and this documentation were built with Claude Code from my plan, and I reviewed and tested them. All Snipe-IT, Docker, GPO and WinRM configuration was done by hand following the runbook.

## Repo structure

```
├── README.md            ← you are here
├── RUNBOOK.md           ← step-by-step build plan with checkboxes
├── TICKETS.md           ← 8 asset tickets and write-ups
├── KICKOFF-PROMPT.md    ← brief for the PowerShell module (Claude Code)
├── docker-compose.yml   ← Snipe-IT + MariaDB
├── .env.example         ← copy to .env (never committed)
├── config/              ← script settings (Snipe-IT URL, model/status/field IDs)
├── samples/             ← fictional fleet CSV for import
├── src/                 ← BayviewInventory module (built in RUNBOOK Phase 5–6)
├── tests/               ← Pester tests
└── screenshots/
```
