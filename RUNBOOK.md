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

- [x] `copy .env.example .env`, then set `DB_PASSWORD` and `MYSQL_ROOT_PASSWORD` to two strong passwords (save them in your password manager)
- [x] Generate the encryption key (this downloads the image the first time):
  ```powershell
  docker compose run --rm app php artisan key:generate --show
  ```
  Copy the whole output, including `base64:`, into `APP_KEY=` in `.env`. **Back it up in your password manager.** Without it, encrypted data in the database can't be read.
- [x] `docker compose up -d`
- ✔ `docker compose ps` shows `db` **healthy** and `app` **running**
- ✔ `docker compose logs app` ends without errors (the first start runs database migrations and takes a minute or two)
- If it says **`cannot assign requested address`**: the VMnet8 adapter isn't up. Check `ipconfig` shows `10.10.10.1`, then `docker compose up -d` again.

### 1.2 Firewall: let the lab VMs reach Snipe-IT

- [x] On the host: Windows Defender Firewall → Advanced → **Inbound Rules → New Rule** → Port → TCP **8081** → Allow → all profiles → name `Lab Snipe-IT 8081` → open the rule → **Scope → Remote IP: `10.10.10.0/24`** only (same pattern as the osTicket rule)
- ✔ From DC01's browser, `http://10.10.10.1:8081` loads
- ✔ **Security check:** from your phone on home Wi-Fi, `http://<laptop's Wi-Fi IP>:8081` does **not** load

### 1.3 Setup wizard (host browser → `http://10.10.10.1:8081`)

- [x] Pre-flight check: everything green except email warnings (no mail server, expected). Screenshot it.
- [x] Create the first admin: username **`snipeadmin`**, your name, `snipeadmin@bayview.internal`, a strong password. This is the break-glass admin.
- [x] Site settings: Site name `Bayview Assets` · Default currency `CAD` · Email domain `bayview.internal` · Username format **first initial + last name** (`jsmith`) · Email format **first initial + last name**. Newer versions don't ask for these in the wizard: set them in **Admin → Settings → General** (and Localization for currency).
- [x] **Admin → Settings → Asset Tags:** auto-increment **on**, prefix **`BPF-`**, zero-fill **4** digits
- ✔ The dashboard loads
- 📸 `p1-01-preflight.png` · `p1-02-dashboard.png`
- [x] `git push`

> Menu names change between Snipe-IT versions. If something isn't where this says, screenshot what you see and match by meaning.

---

## Phase 2: Set up the structure · ~0.5 day

Do these in this order, because later items need the earlier ones.

- [x] **Companies:** `Bayview Precision Fabrication Ltd.`
- [x] **Locations:** `Office`, `Shop Floor`, `Shipping Dock`, `Server Room` (address: Hamilton, ON, Canada; currency CAD)
- [x] **Departments:** Office, Production, Shipping & Receiving, Management, IT (managers optional). The names must match the AD `Department` values exactly (AD's user templates use `Shipping & Receiving`).
- [x] **Suppliers:** `Steeltown Computer Supply` (PCs and laptops) and `Lakeshore Office Systems` (copier lease, the vendor from BAY-007)
- [x] **Manufacturers:** Dell, Lenovo, Samsung, Zebra, Canon, VMware
- [x] **Categories (type Asset):** Desktop, Laptop, Tablet, Server, Label Printer, Multifunction Printer. **(type License):** Software
- [x] **Status labels:** keep or create `Ready to Deploy` (deployable), `Deployed` (deployable), `In Repair` (pending), `Lost/Stolen` (undeployable), `Retired` (archived)
- [x] **Depreciation:** `Computers 3 years` (36 months, floor value `0`, type Amount)
- [x] **Custom fields** (Admin → Custom Fields): create a fieldset **`Computer Inventory`** with text fields `CPU`, `RAM (GB)`, `Disk (GB)`, `Free disk (GB)`, `OS`, `OS build`, `IP address`, `Last boot`, `Last inventory`. Write down each field's **DB column name** (looks like `_snipeit_cpu_1`) in `config/BayviewInventory.config.psd1`. The script needs them.
- [x] **Asset models** (category, manufacturer, depreciation, and fieldset `Computer Inventory` for computers):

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
- [x] `git push`

---

## Phase 3: Import staff and the fleet · ~0.5 day

### 3.1 Staff from Active Directory (on DC01)

- [x] Shared folder so DC01 can read this repo: DC01 **VM → Settings → Options → Shared Folders → Always enabled → Add** → this folder, name `ait`, **Read-only** ✓
- [x] On DC01 as `adm-emignardi`, **check the source data first**:
  ```powershell
  Get-ADUser -Filter * -SearchBase "OU=Users,OU=Bayview,DC=bayview,DC=internal" -Properties mail,department,title |
    Format-Table SamAccountName, GivenName, Surname, mail, Department, Title -AutoSize
  ```
  Look for: the usernames the asset CSV checks out to (`schen`, `pnair`, `kwalsh`, `mkowalski`, `tbergeron`, plus `drossi` for a license), departments that match Phase 2 exactly, and `_tmpl-*` template accounts (they must not be imported). Fix differences in AD, not in the export.
  > Found in this lab: Tom's department was `Shipping` while the template and Jordan used `Shipping & Receiving` (fixed with `Set-ADUser tbergeron -Department 'Shipping & Receiving'`), Jordan had no title, and one template's logon name was `-tmpl-production` (hyphen) instead of `_tmpl-production`, which slipped past the filter. Also check that the templates are disabled: `Get-ADUser -Filter "SamAccountName -like '_tmpl*'" | ft SamAccountName, Enabled`.
- [x] Export the staff list (the folder must exist first, because `Export-Csv` won't create it):
  ```powershell
  New-Item C:\BayviewInventory -ItemType Directory -Force
  Get-ADUser -Filter * -SearchBase "OU=Users,OU=Bayview,DC=bayview,DC=internal" -Properties mail,department,title |
    Where-Object { $_.SamAccountName -notlike '_tmpl*' } |
    Select-Object @{n='First Name';e={$_.GivenName}}, @{n='Last Name';e={$_.Surname}},
                  @{n='Username';e={$_.SamAccountName}}, @{n='Email';e={$_.mail}},
                  @{n='Department';e={$_.Department}}, @{n='Job Title';e={$_.Title}} |
    Export-Csv C:\BayviewInventory\ad-users.csv -NoTypeInformation -Encoding UTF8
  ```
- [x] Still on DC01, open Edge → `http://10.10.10.1:8081` → sign in as `snipeadmin` → **Import** → upload `C:\BayviewInventory\ad-users.csv` → type **Users** → map the columns (`Job Title` → **Title**; the rest map by name) → Import
- ✔ `Import-Csv C:\BayviewInventory\ad-users.csv | Format-Table` shows 8 rows and no templates before you upload
- ✔ **People** lists Karen, Sarah, Priya, Mike, Dan, Tom, Jordan (and Eric) with the right departments and titles; **Departments** still has exactly 5
- 📸 `p3-01-ad-export.png` · `p3-02-users-imported.png`

> **Why export instead of LDAP sync?** Snipe-IT can sync users from AD over LDAP, but Server 2025 requires signed or encrypted LDAP, so it would need the lab CA trusted inside the container (as in Help Desk-in-a-Box Phase 6). That's a stretch goal; the CSV export gets the same result today.

### 3.2 The fleet (fictional records)

- [x] **Import** → upload `\\vmware-host\Shared Folders\ait\samples\assets-import.csv` (or from the host browser) → type **Assets** → map the columns → **Preview** → Import. Most map by name; these differ:

  | CSV column      | Snipe-IT field                                                                                                       |
  | --------------- | -------------------------------------------------------------------------------------------------------------------- |
  | Item Name       | Asset Name                                                                                                           |
  | Model Number    | Model No.                                                                                                            |
  | Warranty Months | Warranty                                                                                                             |
  | Username        | Checked Out to: Username                                                                                             |
  | Notes           | **Asset Notes** (defaults to _Do Not Import_; not _Model Notes_, which would overwrite one note on the shared model) |

- ✔ 12 assets `BPF-0001` to `BPF-0012`; office PCs checked out to Sarah and Priya, laptop to Karen, tablet to Mike, Shipping PC to Tom; shared kiosks, label printer and copier deployed but not checked out
- ✔ No new categories, models, manufacturers, locations or suppliers were created (the importer creates any name it doesn't recognise)
- ✔ **Admin → Settings → Asset Tags:** next auto-increment is `13`, so Phase 6's first new asset gets `BPF-0013`. Recent versions advance it on import; if yours shows a lower number, set it to 13.
- [x] Open one asset and check its history shows the import and check-out
- [x] **Licenses:** add `AutoCAD LT` (Software, 3 seats, fictional) and check out seats to `mkowalski` and `drossi`; add `7-Zip` (free, LGPL, 25 seats, deployed by GPO in BAY-008)
- 📸 `p3-03-assets-list.png` · `p3-04-asset-history.png`
- [x] `git push`

---

## Phase 4: Let DC01 manage CLIENT01 remotely (WinRM by GPO) · ~0.5 day

**This is the only phase that changes the core lab**, and it only _adds_ a GPO.

- [x] Shut down both VMs → snapshots **`DC01-pre-assets`** and **`CLIENT01-pre-assets`** (delete any non-`lab-complete` snapshot first to stay at 2)
- [x] On DC01: Group Policy Management → create **`BAY-C-WinRM`**, link it to `Bayview\Computers\Workstations`
  - Computer Config → Policies → Admin Templates → Windows Components → Windows Remote Management (WinRM) → WinRM Service → **Allow remote server management through WinRM** → Enabled → IPv4 filter **`*`**, IPv6 filter blank
    > ⚠️ The IPv4 filter sets which of the **client's own** addresses WinRM listens on, **not** who may connect. Setting it to `10.10.10.10` (DC01's IP) leaves CLIENT01 with no listener (`winrm enumerate winrm/config/listener` shows `ListeningOn = null`; `winrm get winrm/config/service` shows the GPO filter). The "only DC01" restriction is the firewall rule's scope, next.
  - Computer Config → Policies → Windows Settings → Security Settings → System Services → **Windows Remote Management (WS-Management)** → Automatic
  - Computer Config → Policies → Windows Settings → Security Settings → Windows Defender Firewall with Advanced Security → Inbound Rules → New → **Predefined: Windows Remote Management** → tick only the **Domain, Private** rule → Allow → then open the rule → Advanced → Profiles: **Domain** only → Scope → Remote IP **`10.10.10.10`** (this is what limits WinRM to DC01)
- [x] Before linking, check `Get-ADComputer CLIENT01` is in `OU=Workstations` and `adm-emignardi` is in Domain Admins
- [x] On CLIENT01: `gpupdate /force`, then restart; `gpresult /r /scope computer` lists `BAY-C-WinRM`
- ✔ On DC01: `Test-WSMan CLIENT01` returns a response
- ✔ On DC01: `Invoke-Command -ComputerName CLIENT01 -ScriptBlock { hostname }` returns `CLIENT01`
- ✔ On DC01: `Get-CimInstance Win32_BIOS -ComputerName CLIENT01` shows a serial starting `VMware-`
- ✔ **Restriction test** from the host: `Test-NetConnection <CLIENT01 IP> -Port 5985` returns `TcpTestSucceeded : False` (WinRM listens, but the firewall only admits DC01)
- 📸 `p4-01-gpo-winrm.png` · `p4-02-test-wsman.png` · `p4-03-restriction-test.png`
- [x] `git push`

> **Interview point:** why limit WinRM to one management IP? (Least privilege: attackers love remote management.) Which control actually enforces it? (The firewall scope; the WinRM IPv4 filter only picks listen addresses.) Why port 5985 is HTTP but still encrypted inside a domain (Kerberos encrypts the WinRM session)?

---

## Phase 5: Inventory script (`Get-BayviewInventory`) · ~1 day

Give Claude Code the kickoff prompt and ask for **Phase 5 only**.

- [x] Collects for each computer: name, serial, manufacturer, model, CPU, RAM (GB), disk size and free space (GB), OS and build, IP address, last boot time, and the time of the inventory
- [x] Gets the computer list from AD (`OU=Workstations` plus the Domain Controllers OU) or a `-ComputerName` list
- [x] Unreachable computers produce a row with `Status = Unreachable` instead of stopping the run
- [x] Exports CSV to `C:\BayviewInventory\inventory-<date>.csv`
- ✔ Pester tests pass on the host (CIM cmdlets mocked)
- ✔ On DC01 (copy code with `robocopy "\\vmware-host\Shared Folders\ait" C:\Tools\Inventory /MIR /XD .git screenshots /XF .env *.sql`): `Get-BayviewInventory | Format-Table` shows DC01 and CLIENT01 with real values
- ✔ Shut CLIENT01 down and run it again: CLIENT01 shows `Unreachable`, DC01 still reported
- 📸 `p5-01-inventory-table.png` · `p5-02-unreachable.png`
- [x] `git push`

---

## Phase 6: Sync to Snipe-IT (`Sync-BayviewSnipeAsset`) · ~1 day

- [x] In Snipe-IT, create an **API user** `svc-inventory-api`: login enabled, company Bayview, department IT. Permissions: Super User and Admin **deny**; Assets **View, Create, Edit** grant (everything else denied); **Self → Create API Keys** grant (so it can make its own token)
- [x] Sign in **as the service account** (private window) → profile → **Manage API Keys** → create a token named `DC01 inventory`, copy it (shown only once). A token always acts with the permissions of the user who created it, so never create it as `snipeadmin`.
- [x] On DC01 as `adm-emignardi`, save the token encrypted for that account only (DPAPI), straight from the clipboard, then wipe the clipboard:

  ```powershell
  (Get-Clipboard -Raw).Trim() | ConvertTo-SecureString -AsPlainText -Force | Export-Clixml C:\BayviewInventory\snipe-token.xml
  Set-Clipboard -Value ' '
  ```

  > ⚠️ Don't use `Read-Host -AsSecureString` and Ctrl+V: in the Windows PowerShell console, Ctrl+V types one control character instead of pasting, and the asterisks hide it. That's what happened here (the saved token was 1 character long). Also clear the host's clipboard history (Win+V).

  (Only `adm-emignardi` on DC01 can decrypt this file. Never paste the token into a script, a chat or the repo.)

- ✔ **Check the token before relying on it** (prints only a length, a username and a count):
  ```powershell
  (Import-Clixml C:\BayviewInventory\snipe-token.xml).Length      # ~1000+, not 1
  $token = [pscredential]::new('x', (Import-Clixml C:\BayviewInventory\snipe-token.xml)).GetNetworkCredential().Password
  $h = @{ Authorization = "Bearer $token"; Accept = 'application/json' }
  (Invoke-RestMethod 'http://10.10.10.1:8081/api/v1/users/me' -Headers $h).username        # svc-inventory-api
  (Invoke-RestMethod 'http://10.10.10.1:8081/api/v1/hardware?limit=1' -Headers $h).total   # 12
  Remove-Variable token, h
  ```
  401 = bad or truncated token · 403 = token OK but not allowed (permissions, or the bug below)

### Known issue: Snipe-IT v8.8.4 rejects every personal API token (403)

- **Symptom:** every API call with a valid token returns **403**. Windows PowerShell 5.1 hides the response body; the real message is _"This OAuth token is scoped for MCP use only and cannot be used against the REST API."_
- **Cause:** v8.8.4's new `RejectMcpOnlyTokensOnRestApi` middleware identifies personal tokens with `$client->personal_access_client`, a column Laravel Passport 13 removed, so the check is always false. (Confirmed in the container with `php artisan tinker`: `personal_access_client` is NULL, `hasGrantType('personal_access')` is true.) Permissions, token owner and token were all correct.
- **Workaround (local hotfix):** [patches/RejectMcpOnlyTokensOnRestApi.php](patches/RejectMcpOnlyTokensOnRestApi.php) changes that one line to `$client->hasGrantType('personal_access')`, and [docker-compose.override.yml](docker-compose.override.yml) mounts it read-only over the original. Steps: back up the database → set `APP_VERSION=v8.8.4` in `.env` (so an upgrade can't mix new code with the old patched file) → `docker compose up -d` → confirm with `docker compose exec app grep -n "hasGrantType" /var/www/html/app/Http/Middleware/RejectMcpOnlyTokensOnRestApi.php` → re-run the token check above.
- **Before upgrading Snipe-IT:** delete `docker-compose.override.yml`, upgrade, test the token. If it works, delete `patches/` too; if not, re-apply the fix to the new version's file.
- Changing the token's scopes in the database does **not** work: Passport reads scopes from inside the signed token, not from the database.
- [x] Claude Code builds Phase 6: match each inventoried computer by **serial** (`/api/v1/hardware/byserial/{serial}`); update the custom fields if found; create the asset (model `VMware Virtual Platform`, status from config) if not; flag a name/serial conflict instead of creating a duplicate; `-WhatIf` support
- [x] On DC01: copy the code and load the module **in the same window** you'll run it from (`Import-Module` only lasts for that window):
  ```powershell
  robocopy "\\vmware-host\Shared Folders\ait" C:\Tools\Inventory /MIR /XD .git screenshots /XF .env *.sql
  Import-Module C:\Tools\Inventory\src\BayviewInventory\BayviewInventory.psd1 -Force
  Get-Command -Module BayviewInventory     # both Get-BayviewInventory and Sync-BayviewSnipeAsset
  ```
- ✔ `Get-BayviewInventory | Sync-BayviewSnipeAsset -WhatIf | Format-Table ComputerName, Action, Message -Wrap` lists the planned creates/updates and changes nothing in Snipe-IT (still 12 assets)
- ✔ Real run (`Get-BayviewInventory | Sync-BayviewSnipeAsset | Format-Table ComputerName, Action, AssetTag, Message -Wrap`): CLIENT01 `BPF-0013` and DC01 `BPF-0014` **Created**, with CPU, RAM, disk, OS, IP, Last boot and Last inventory filled in
- ✔ Run it again: both **Updated**, same tags, 14 assets, no duplicates. The asset history shows the changes made by `svc-inventory-api`.
- 📸 `p6-01-whatif.png` · `p6-02-assets-in-snipe.png` · `p6-03-custom-fields-filled.png`
- [x] `git push`

---

## Phase 7: Work the tickets · ~1 day

Work through the five core tickets in [TICKETS.md](TICKETS.md) in order (AST-001, 002, 003, 004, 006; AST-005, 007 and 008 are optional stretch tickets). For each: log it in **osTicket** as the user, work it as `emignardi` in osTicket, do the asset work in **Snipe-IT** (as `snipeadmin` in this lab), link the asset tag in the ticket and the ticket number in the asset's notes, then fill in the write-up.

- 📸 At least 2 per ticket
- [x] Push after every 2–3 tickets

---

## Phase 8: Wrap up · ~0.5 day

- [x] Add your best 8–10 screenshots to the README
- [x] Write **Lessons learned**
- [x] README status → ✅ Complete
- [x] Snapshots: back to 2 per VM. Decide whether `*-pre-assets` or `*-lab-complete` stays.
- [x] Final `git push`, pin the repo
- [x] Tell Claude "IT Asset Inventory is finished" → final resume bullets + profile update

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
| Copy code to DC01         | `robocopy "\\vmware-host\Shared Folders\ait" C:\Tools\Inventory /MIR /XD .git screenshots /XF .env *.sql`                                                                                                                                                                                                                   |
