# RUNBOOK: IT Asset Inventory (Snipe-IT + CIM script)

Step-by-step build plan. **You do every configuration step yourself**; the PowerShell module in Phases 5–6 is built with Claude Code from [KICKOFF-PROMPT.md](KICKOFF-PROMPT.md), and you review, test and explain it. Each step has a check (✔) and screenshot checkpoints (📸) named `pN-NN-short-name.png`.

**Pace:** about 5–6 days at 3–4 hours a day.
**Deadline:** CLIENT01's Windows 11 evaluation ends around **late February 2027** (`slmgr /dlv` on CLIENT01 shows the exact date). Phases 4–7 need it.

---

## Rules for the whole project

1. **End every session with a `git push`.**
2. **Disk floor: 40 GB free** on the host. The Snipe-IT images add about 1–1.5 GB.
3. **At most 2 snapshots per VM.** Keep `*-lab-complete`. Take `DC01-pre-assets` and `CLIENT01-pre-assets` before Phase 4 (the first change to the core lab).
4. **Never delete files inside a VM's folder by hand.**
5. **Don't touch the Help Desk-in-a-Box Docker stack.** Never rename its folder and never run `docker compose down -v` there. This project has its own compose project (`bayview-assets`) with its own volumes.
6. **No real passwords or API tokens in the repo.** `.env` and the token file are ignored by Git.
7. **RAM:** DC01 4 GB + CLIENT01 4 GB + Docker. If the host gets sluggish with both stacks running, stop osTicket while you work (`docker compose stop` in the Help Desk-in-a-Box folder; it keeps all data) and start it again when you need to log tickets.
8. **Stuck for more than 30 minutes?** Note what you tried, then ask Claude with the exact error and a screenshot.

### Lab values

| Item                     | Value                            |
| ------------------------ | -------------------------------- |
| Host VMnet8 IP           | `10.10.10.1`                     |
| osTicket (existing)      | `http://10.10.10.1:8080`         |
| **Snipe-IT (new)**       | **`http://10.10.10.1:8081`**     |
| DC01 / CLIENT01          | `10.10.10.10` / DHCP `.100–.199` |
| Asset tag prefix         | `BPF-`                           |
| Compose project name     | `bayview-assets`                 |
| Inventory output on DC01 | `C:\BayviewInventory\`           |

---

## Phase 0: Prep and repo · ~0.5 day

- [x] Write down your free disk space: `117 GB`
- [x] Create a **public** GitHub repo `it-asset-inventory`. `git init` here and add the remote.
- [x] First commit: `Initial plan and Snipe-IT stack`
- [x] Check Docker Desktop is running and the osTicket stack is healthy: in the Help Desk-in-a-Box folder, `docker compose ps`
- [x] `git push`

---

## Phase 1: Start Snipe-IT · ~0.5 day

### 1.1 Configure and start the stack (host, in this folder)

- [ ] `copy .env.example .env`, then set `DB_PASSWORD` and `MYSQL_ROOT_PASSWORD` to two strong passwords (save them in your password manager)
- [ ] Generate the encryption key (this downloads the image the first time):
  ```powershell
  docker compose run --rm app php artisan key:generate --show
  ```
  Copy the whole output, including `base64:`, into `APP_KEY=` in `.env`. **Back it up in your password manager.** Without it, encrypted data in the database can't be read.
- [ ] `docker compose up -d`
- ✔ `docker compose ps` shows `db` **healthy** and `app` **running**
- ✔ `docker compose logs app` ends without errors (the first start runs database migrations and takes a minute or two)
- If it says **`cannot assign requested address`**: the VMnet8 adapter isn't up. Check `ipconfig` shows `10.10.10.1`, then `docker compose up -d` again.

### 1.2 Firewall: let the lab VMs reach Snipe-IT

- [ ] On the host: Windows Defender Firewall → Advanced → **Inbound Rules → New Rule** → Port → TCP **8081** → Allow → all profiles → name `Lab Snipe-IT 8081` → open the rule → **Scope → Remote IP: `10.10.10.0/24`** only (same pattern as the osTicket rule)
- ✔ From DC01's browser, `http://10.10.10.1:8081` loads
- ✔ **Security check:** from your phone on home Wi-Fi, `http://<laptop's Wi-Fi IP>:8081` does **not** load

### 1.3 Setup wizard (host browser → `http://10.10.10.1:8081`)

- [ ] Pre-flight check: everything green except email warnings (no mail server, expected). Screenshot it.
- [ ] Create the first admin: username **`snipeadmin`**, your name, `snipeadmin@bayview.internal`, a strong password. This is the break-glass admin.
- [ ] Site settings: Site name `Bayview Assets` · Default currency `CAD` · Email domain `bayview.internal` · Username format **first initial + last name** (`jsmith`) · Email format **first initial + last name**
- [ ] **Admin → Settings → Asset Tags:** auto-increment **on**, prefix **`BPF-`**, zero-fill **4** digits
- ✔ The dashboard loads
- 📸 `p1-01-preflight.png` · `p1-02-dashboard.png`
- [ ] `git push`

> Menu names change between Snipe-IT versions. If something isn't where this says, screenshot what you see and match by meaning.

---

## Phase 2: Set up the structure · ~0.5 day

Do these in this order, because later items need the earlier ones.

- [ ] **Companies:** `Bayview Precision Fabrication Ltd.`
- [ ] **Locations:** `Office`, `Shop Floor`, `Shipping Dock`, `Server Room` (address: Hamilton, ON, Canada; currency CAD)
- [ ] **Departments:** Office, Production, Shipping, Management, IT (managers optional)
- [ ] **Suppliers:** `Steeltown Computer Supply` (PCs and laptops) and `Lakeshore Office Systems` (copier lease, the vendor from BAY-007)
- [ ] **Manufacturers:** Dell, Lenovo, Samsung, Zebra, Canon, VMware
- [ ] **Categories (type Asset):** Desktop, Laptop, Tablet, Server, Label Printer, Multifunction Printer. **(type License):** Software
- [ ] **Status labels:** keep or create `Ready to Deploy` (deployable), `Deployed` (deployable), `In Repair` (pending), `Lost/Stolen` (undeployable), `Retired` (archived)
- [ ] **Depreciation:** `Computers 3 years` (36 months)
- [ ] **Custom fields** (Admin → Custom Fields): create a fieldset **`Computer Inventory`** with text fields `CPU`, `RAM (GB)`, `Disk (GB)`, `Free disk (GB)`, `OS`, `OS build`, `IP address`, `Last boot`, `Last inventory`. Write down each field's **DB column name** (looks like `_snipeit_cpu_1`) in `config/BayviewInventory.config.psd1`. The script needs them.
- [ ] **Asset models** (category, manufacturer, depreciation, and fieldset `Computer Inventory` for computers):

| Model                        | Category              | Manufacturer | Fieldset           |
| ---------------------------- | --------------------- | ------------ | ------------------ |
| OptiPlex 7020 Micro          | Desktop               | Dell         | Computer Inventory |
| OptiPlex 7020 Tower          | Desktop               | Dell         | Computer Inventory |
| OptiPlex 7070 Micro          | Desktop               | Dell         | Computer Inventory |
| ThinkPad T14 Gen 5           | Laptop                | Lenovo       | Computer Inventory |
| ThinkPad E14 Gen 6           | Laptop                | Lenovo       | Computer Inventory |
| Galaxy Tab Active5           | Tablet                | Samsung      | none               |
| ZD421                        | Label Printer         | Zebra        | none               |
| imageRUNNER ADVANCE DX C3926 | Multifunction Printer | Canon        | none               |
| VMware Virtual Platform      | Server / Desktop\*    | VMware       | Computer Inventory |

\* One model for both VMs is fine; set its category to Desktop. Write down the **model ID** and the **status label IDs** (hover the edit link or open the item: the ID is in the URL) in the config file.

- 📸 `p2-01-locations.png` · `p2-02-models.png` · `p2-03-custom-fields.png`
- [ ] `git push`

---

## Phase 3: Import staff and the fleet · ~0.5 day

### 3.1 Staff from Active Directory (on DC01)

- [ ] Shared folder so DC01 can read this repo: DC01 **VM → Settings → Options → Shared Folders → Always enabled → Add** → this folder, name `ait`, **Read-only** ✓
- [ ] On DC01 as `adm-emignardi`, export the staff list:
  ```powershell
  New-Item C:\BayviewInventory -ItemType Directory -Force
  Get-ADUser -Filter * -SearchBase "OU=Users,OU=Bayview,DC=bayview,DC=internal" -Properties mail,department,title |
    Select-Object @{n='First Name';e={$_.GivenName}}, @{n='Last Name';e={$_.Surname}},
                  @{n='Username';e={$_.SamAccountName}}, @{n='Email';e={$_.mail}},
                  @{n='Department';e={$_.Department}}, @{n='Job Title';e={$_.Title}} |
    Export-Csv C:\BayviewInventory\ad-users.csv -NoTypeInformation -Encoding UTF8
  ```
- [ ] Still on DC01, open Edge → `http://10.10.10.1:8081` → sign in as `snipeadmin` → **Import** → upload `C:\BayviewInventory\ad-users.csv` → type **Users** → map the columns → Import
- ✔ **People** lists Karen, Sarah, Priya, Mike, Dan, Tom, Jordan (and Eric) with the right departments
- 📸 `p3-01-ad-export.png` · `p3-02-users-imported.png`

> **Why export instead of LDAP sync?** Snipe-IT can sync users from AD over LDAP, but Server 2025 requires signed or encrypted LDAP, so it would need the lab CA trusted inside the container (as in Help Desk-in-a-Box Phase 6). That's a stretch goal; the CSV export gets the same result today.

### 3.2 The fleet (fictional records)

- [ ] **Import** → upload `\\vmware-host\Shared Folders\ait\samples\assets-import.csv` (or from the host browser) → type **Assets** → map the columns (Asset Tag, Item Name, Category, Model Name, Manufacturer, Serial, Status, Location, Purchase Date, Purchase Cost, Supplier, Warranty, Notes, Username = checkout) → Import
- ✔ 12 assets `BPF-0001` to `BPF-0012`; office PCs checked out to Sarah and Priya, laptop to Karen, tablet to Mike, Shipping PC to Tom
- [ ] Open one asset and check its history shows the import and check-out
- [ ] **Licenses:** add `AutoCAD LT` (Software, 3 seats, fictional) and check out seats to `mkowalski` and `drossi`; add `7-Zip` (free, LGPL, 25 seats, deployed by GPO in BAY-008)
- 📸 `p3-03-assets-list.png` · `p3-04-asset-history.png`
- [ ] `git push`

---

## Phase 4: Let DC01 manage CLIENT01 remotely (WinRM by GPO) · ~0.5 day

**This is the only phase that changes the core lab**, and it only _adds_ a GPO.

- [ ] Shut down both VMs → snapshots **`DC01-pre-assets`** and **`CLIENT01-pre-assets`** (delete any non-`lab-complete` snapshot first to stay at 2)
- [ ] On DC01: Group Policy Management → create **`BAY-C-WinRM`**, link it to `Bayview\Computers\Workstations`
  - Computer Config → Policies → Admin Templates → Windows Components → Windows Remote Management (WinRM) → WinRM Service → **Allow remote server management through WinRM** → Enabled → IPv4 filter **`10.10.10.10`** (only DC01), IPv6 filter blank
  - Computer Config → Policies → Windows Settings → Security Settings → System Services → **Windows Remote Management (WS-Management)** → Automatic
  - Computer Config → Policies → Windows Settings → Security Settings → Windows Defender Firewall with Advanced Security → Inbound Rules → New → **Predefined: Windows Remote Management** → keep the **Domain** profile rule only → Allow → then open the rule → Scope → Remote IP **`10.10.10.10`**
- [ ] On CLIENT01: `gpupdate /force`, then restart
- ✔ On DC01: `Test-WSMan CLIENT01` returns a response
- ✔ On DC01: `Invoke-Command -ComputerName CLIENT01 -ScriptBlock { hostname }` returns `CLIENT01`
- ✔ On DC01: `Get-CimInstance Win32_BIOS -ComputerName CLIENT01` shows a serial starting `VMware-`
- 📸 `p4-01-gpo-winrm.png` · `p4-02-test-wsman.png`
- [ ] `git push`

> **Interview point:** why limit WinRM to one management IP? (Least privilege: attackers love remote management.) Why port 5985 is HTTP but still encrypted inside a domain (Kerberos encrypts the WinRM session)?

---

## Phase 5: Inventory script (`Get-BayviewInventory`) · ~1 day

Give Claude Code the kickoff prompt and ask for **Phase 5 only**.

- [ ] Collects for each computer: name, serial, manufacturer, model, CPU, RAM (GB), disk size and free space (GB), OS and build, IP address, last boot time, and the time of the inventory
- [ ] Gets the computer list from AD (`OU=Workstations` plus the Domain Controllers OU) or a `-ComputerName` list
- [ ] Unreachable computers produce a row with `Status = Unreachable` instead of stopping the run
- [ ] Exports CSV to `C:\BayviewInventory\inventory-<date>.csv`
- ✔ Pester tests pass on the host (CIM cmdlets mocked)
- ✔ On DC01 (copy code with `robocopy "\\vmware-host\Shared Folders\ait" C:\Tools\Inventory /MIR /XD .git screenshots`): `Get-BayviewInventory | Format-Table` shows DC01 and CLIENT01 with real values
- ✔ Shut CLIENT01 down and run it again: CLIENT01 shows `Unreachable`, DC01 still reported
- 📸 `p5-01-inventory-table.png` · `p5-02-unreachable.png`
- [ ] `git push`

---

## Phase 6: Sync to Snipe-IT (`Sync-BayviewSnipeAsset`) · ~1 day

- [ ] In Snipe-IT, create an **API user** `svc-inventory-api` (not an admin; give it permission to view, create and edit assets only) → sign in as it → profile → **Manage API Keys** → create a token named `DC01 inventory`
- [ ] On DC01, save the token encrypted for your account only (DPAPI):
  ```powershell
  Read-Host "Snipe-IT API token" -AsSecureString | Export-Clixml C:\BayviewInventory\snipe-token.xml
  ```
  (Only `adm-emignardi` on DC01 can decrypt this file. Never paste the token into a script or the repo.)
- [ ] Claude Code builds Phase 6: match each inventoried computer by **serial** (`/api/v1/hardware/byserial/{serial}`); update the custom fields if found; create the asset (model `VMware Virtual Platform`, status from config) if not; flag a name/serial conflict instead of creating a duplicate; `-WhatIf` support
- ✔ `Sync-BayviewSnipeAsset -WhatIf` lists the planned creates/updates and changes nothing in Snipe-IT
- ✔ Real run: DC01 and CLIENT01 appear in Snipe-IT with CPU, RAM, disk, OS, IP and Last inventory filled in
- ✔ Run it again: both **updated**, no duplicates
- 📸 `p6-01-whatif.png` · `p6-02-assets-in-snipe.png` · `p6-03-custom-fields-filled.png`
- [ ] `git push`

---

## Phase 7: Work the tickets · ~1 day

Work through [TICKETS.md](TICKETS.md) in order. For each: log it in **osTicket** as the user, work it as `emignardi`, do the asset work in **Snipe-IT**, link the asset tag in the ticket and the ticket number in the asset's notes, then fill in the write-up.

- 📸 At least 2 per ticket
- [ ] Push after every 2–3 tickets

---

## Phase 8: Wrap up · ~0.5 day

- [ ] Add your best 8–10 screenshots to the README
- [ ] Write **Lessons learned**
- [ ] README status → ✅ Complete
- [ ] Snapshots: back to 2 per VM. Decide whether `*-pre-assets` or `*-lab-complete` stays.
- [ ] Final `git push`, pin the repo
- [ ] Tell Claude "IT Asset Inventory is finished" → final resume bullets + profile update

---

## Quick reference

| Task                      | Command                                                                                                                                                                                                                                                                                                                     |
| ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Stack status / logs       | `docker compose ps` · `docker compose logs -f app`                                                                                                                                                                                                                                                                          |
| Stop (keeps data)         | `docker compose stop` or `docker compose down`                                                                                                                                                                                                                                                                              |
| ⚠️ Wipe all Snipe-IT data | `docker compose down -v` (**deletes the database; only to start over on purpose**)                                                                                                                                                                                                                                          |
| Back up the database      | `docker compose exec db sh -c 'mariadb-dump -u root -p"$MYSQL_ROOT_PASSWORD" --single-transaction snipeit > /tmp/snipeit-backup.sql'` then `docker compose cp db:/tmp/snipeit-backup.sql .\snipeit-backup.sql` (dump inside the container, then copy it out, so PowerShell doesn't re-encode it; `*.sql` is ignored by Git) |
| Test WinRM                | `Test-WSMan CLIENT01`                                                                                                                                                                                                                                                                                                       |
| Ask a PC for its serial   | `Get-CimInstance Win32_BIOS -ComputerName CLIENT01 \| Select SerialNumber`                                                                                                                                                                                                                                                  |
| Copy code to DC01         | `robocopy "\\vmware-host\Shared Folders\ait" C:\Tools\Inventory /MIR /XD .git screenshots`                                                                                                                                                                                                                                  |
