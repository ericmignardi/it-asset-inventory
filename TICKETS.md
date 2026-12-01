# Asset Tickets: Bayview Precision Fabrication

Five core asset-management tickets (AST-001 to AST-004 and AST-006), each logged in osTicket by the requester and worked by me (`emignardi`), with the asset work done in Snipe-IT. Three more (AST-005, AST-007, AST-008) are [stretch tickets](#stretch-tickets-optional) for later.

> **Lab note:** Snipe-IT work was done as the break-glass `snipeadmin` account. In production, each technician would use a named Admin account so every action is attributable.

**How to use this file**

1. Do the **Lab setup** steps (not part of the write-up).
2. Submit the ticket in osTicket as the requester, in their words.
3. Work it yourself first. Open the hint only if you're stuck.
4. Cross-link: the asset tag (`BPF-00xx`) in the ticket, and the ticket number in the asset's notes.
5. Fill in every **Write-up** field in your own words.

---

## AST-001: Laptop for a new hire

| Field | Value |
|---|---|
| Reported by | Karen Walsh (General Manager) |
| Help topic / SLA | New Hire / Offboarding · Standard |
| osTicket | #912461 · ✅ Closed |
| Asset | `BPF-0010` |

**User's words:** "Jordan in Shipping needs a laptop for the dock office. Is there a spare?"

**Lab setup:** none. `BPF-0010` (ThinkPad T14) is Ready to Deploy. (If you've finished the User Lifecycle toolkit, use one of its new hires instead of Jordan.)

**Write-up**

- **How the spare was chosen:** I filtered Snipe-IT's assets to the Laptop category instead of assuming which one was free. There are three laptops: `BPF-0003` is deployed to Karen, `BPF-0011` is In Repair (cracked hinge, waiting for a part), and `BPF-0010`, a ThinkPad T14 Gen 5, was the only one with the status **Ready to Deploy**. It was bought on 2025-01-20 with a 36-month warranty, so it's covered until January 2028. A laptop also suits a dock office that Jordan may move around.
- **Check-out details (asset, user, location, expected check-in):** `BPF-0010` (SPARE-LT01, serial `LAB-LNT14-0010`) was checked out to **Jordan Lee (`jlee`)** on 2026-12-01, status **Deployed**. I set Jordan's location to **Shipping Dock** in Snipe-IT so the laptop is recorded where it's actually used: an asset checked out to a person follows that person's location. I left the expected check-in date blank because it's an ongoing assignment that ends at offboarding. The check-out note links back to this ticket: *"AST-001, osTicket #912461. Laptop for the dock office, requested by Karen Walsh."*
- **Label printed / asset tag confirmed on the device:** I generated the asset label for `BPF-0010` in Snipe-IT (Assets → select → Generate Labels). On real hardware, I'd put it on the underside of the laptop and check that the tag and serial on the device match the record before handing it over. In osTicket, I added an internal note with the tag, model, serial and assignee.
- **Message to the requester:**
  > Hi Karen, good news: we had a spare. I've assigned a ThinkPad T14 laptop (asset tag BPF-0010) to Jordan for the dock office. Jordan can sign in with their usual Bayview username and password. If anything isn't working, Jordan can log a ticket with the help desk. The laptop is now recorded under Jordan's name, so if Jordan ever leaves the company, it comes back to IT to be wiped and reissued. Thanks, Eric (IT Support)

<details><summary>Hint</summary>

Filter assets by status **Ready to Deploy** and category Laptop. Check out `BPF-0010` to `jlee`, location Shipping Dock, with a note `AST-001`. Generate the label (Assets → select → Generate Labels) and screenshot it. Mention in the reply that the laptop is now tied to Jordan, and that it's returned to IT if Jordan leaves (sets up AST-002).

</details>

---

## AST-002: Equipment return at offboarding

| Field | Value |
|---|---|
| Reported by | Tom Bergeron (Shipping Coordinator) |
| Help topic / SLA | New Hire / Offboarding · Standard |
| osTicket | #777463 · ✅ Closed |
| Asset | `BPF-0010` |

**User's words:** "Jordan's last day was Friday. The laptop's on my desk. What do I do with it?"

**Lab setup:** AST-001 done. (Don't offboard `jlee` in AD for this; the asset steps are the point. If you've built the toolkit, pair this with its offboarding test.)

**Write-up**

- **Check-in steps:** I opened `BPF-0010` in Snipe-IT and confirmed it was the laptop checked out to Jordan Lee under AST-001. I checked it in from `jlee` with status **In Repair** (not Ready to Deploy, because it hadn't been wiped yet), location **Office** (IT storage), and a note linking this ticket: *"AST-002, osTicket #777463. … after Jordan Lee's last day. Pending wipe and reimage."* Snipe-IT logged the check-in with both changes: status Deployed → In Repair, and location Shipping Dock → Office. I added an internal note in osTicket with the asset tag and the status changes.
- **Data handling before reuse (what you'd do on real hardware):** Before wiping, I'd ask Karen (as manager) whether anything on the laptop needs to be kept, and copy it to the right shared folder. Then I'd reset it completely (Windows **Reset this PC → Remove everything**, or reimage it with the standard build), sign in once to confirm it works, check the asset label is still on the device, and only then mark it ready. With BitLocker, a reset also generates a new encryption key, so the old data can't be recovered. In this lab there's no physical laptop, so I recorded the wipe in the asset notes: *"2026-12-01: wiped and reimaged (AST-002). Ready for reissue."*
- **Final status and location:** `BPF-0010` is **Ready to Deploy**, unassigned, at **Office**. It went through two status steps (In Repair, then Ready to Deploy) so that a returned device can't be issued to someone else before it's wiped. Its history now tells the whole lifecycle: created at import → checked out to Jordan (AST-001) → checked in (AST-002) → wiped and back in stock.
- **Reply to Tom:**
  > Hi Tom, thanks for keeping Jordan's laptop safe. I've collected it and logged the return against asset tag BPF-0010, so there's nothing else you need to do. It will be wiped and reset before it's given to anyone else. Thanks, Eric (IT Support)

<details><summary>Hint</summary>

Check in `BPF-0010` with a note (`AST-002, returned by Tom Bergeron`), status **In Repair** until it's wiped and reimaged, then **Ready to Deploy**. On real hardware: back up anything the manager needs, then reset/reimage (Windows "Reset this PC → remove everything" or a reimage), and remove the old device object from AD if the name changes. Thank Tom and tell him it's been collected and logged.

</details>

---

## AST-003: "My computer is really slow"

| Field | Value |
|---|---|
| Reported by | Sarah Chen (Office Administrator) |
| Help topic / SLA | Hardware · Standard |
| osTicket | #220251 · ✅ Resolved (recommendation made) |
| Asset | `BPF-0013` (CLIENT01, standing in for Sarah's PC in the lab) |

**User's words:** "My computer has been crawling all week, especially in the afternoon. Can I get a new one?"

**Lab setup:** don't restart CLIENT01 for a few days before this ticket (so uptime is high), then run the inventory sync. *(Done without waiting: I diagnosed the machine as it actually was, with under an hour of uptime, which ruled out uptime as the cause.)*

**Write-up**

- **What the inventory data showed (RAM, free disk, last boot):** Before touching the PC, I ran `Get-BayviewInventory -ComputerName CLIENT01 | Sync-BayviewSnipeAsset` from DC01 and read the record for `BPF-0013` in Snipe-IT: **4 GB RAM**, **32.1 GB free on C:**, last boot **2026-12-01 10:18**, inventoried at 11:05. The asset history also shows each field change over time (free disk 32.3 → 32.1 GB since the previous sync), so trends are visible without remoting in.
- **Theory → test → result:**
  1. *Not restarted in days* → checked `LastBootUpTime` remotely → uptime was **0.8 hours** → **ruled out**.
  2. *Disk full* → C: has **32 GB free (51%)** → **ruled out**.
  3. *Not enough RAM for the workload* → signed in as `schen`, opened a typical office workload (Edge with several tabs, File Explorer, Notepad), then checked Task Manager and queried memory remotely with `Get-CimInstance Win32_OperatingSystem -ComputerName CLIENT01` → **85% of 4 GB in use, 0.6 GB free**, with Edge using the most memory → **confirmed**. Windows has to keep swapping memory to disk at that level, and it gets worse as more tabs and apps pile up during the day, which matches "especially in the afternoon".
  4. Installed the pending Windows updates so the machine was fully patched; the memory picture didn't change.
- **Fix or recommendation:** Not a new PC: Sarah's assigned OptiPlex 7020 (`BPF-0001`) was bought in March 2024 and is under warranty until March 2027, and the CPU and disk aren't the bottleneck. I recommended a **RAM upgrade from 4 GB to 8 GB**, which costs a small fraction of a replacement and directly fixes the cause. In the meantime: close tabs that aren't needed and restart at the end of each day. The upgrade is a purchase, so it would go to Karen for approval as its own request.
- **Reply to Sarah:**
  > Hi Sarah, I looked into your computer's performance. It's fully updated, the disk has plenty of free space, and it had been restarted recently, so none of those are the problem. The issue is memory: with your usual programs open, it's using about 85% of its 4 GB of RAM, which is why it slows down as the day goes on. Rather than replacing the computer, I'm recommending a memory upgrade from 4 GB to 8 GB. It costs a fraction of a new PC and fixes the actual cause. Until then, closing browser tabs you're not using will help. Thanks, Eric (IT Support)

<details><summary>Hint</summary>

Open CLIENT01 in Snipe-IT: RAM 4 GB, free disk, and **Last boot** several days ago. Check live: Task Manager → Performance and Processes; `Get-CimInstance Win32_OperatingSystem | Select LastBootUpTime, FreePhysicalMemory`. Most likely: no restart in days plus low RAM. Restart and pending updates first, re-test. If it's still slow, a RAM upgrade (4 → 8 GB) is the cost-effective recommendation, not a new PC. Show the data in the reply in plain words.

</details>

---

## AST-004: Laptop left on the GO train

| Field | Value |
|---|---|
| Reported by | Karen Walsh (by phone) |
| Help topic / SLA | Hardware · Urgent |
| Priority | High |
| osTicket | #163673 · ✅ Closed (30-day review scheduled) |
| Assets | `BPF-0003` (lost) · `BPF-0010` (replacement) |

**User's words:** "I think I left my work laptop on the GO train last night. I've called Metrolinx lost and found but nothing yet."

**Lab setup:** none. Karen's laptop is `BPF-0003`.

**Write-up**

- **Immediate security steps (accounts, sessions):** Security came before paperwork. Because Karen phoned it in, I logged the ticket for her (source: Phone, priority High), then **verified that the caller really was Karen** by calling her back on the number in the company directory. A "lost laptop" call from an executive is a classic social-engineering pretext for a password reset. On DC01, I checked her account (enabled, last sign-in 2026-11-25), **reset her AD password** with `Set-ADAccountPassword -Reset`, typing the temporary password at a hidden prompt, and set **"must change password at next logon"**, so a password cached on the lost laptop is useless to whoever finds it. I gave her the temporary password by phone, never by email. After the reset, `PasswordLastSet` came back **blank**. That's expected: "must change at next logon" works by setting `pwdLastSet` to 0, so there's no date until she picks her own password. I didn't disable her account, because she still needs to work. Both calls are recorded as internal notes in the ticket.
- **Asset record changes:** I checked in `BPF-0003` (ThinkPad T14, MGT-LT01) from Karen with status **Lost/Stolen** and the note *"AST-004, osTicket #163673. Reported lost by Karen Walsh on the GO train… Metrolinx lost & found contacted. AD password reset."* I kept the record rather than deleting it, because its history (who had it, when it was lost, what was done) matters for audits and any insurance claim. Her replacement is `BPF-0010`, the spare that was wiped and returned to stock in AST-002 (`BPF-0011` was still In Repair), checked out to Karen with the note *"AST-004, osTicket #163673. Replacement for lost BPF-0003."*
- **What would also happen in a company with BitLocker/MDM:** With **BitLocker**, the lost laptop's drive is encrypted, so the data can't be read without the recovery key, which is stored in AD/Entra rather than on the device. That turns a data breach into just a hardware loss. With **MDM** (Intune), I'd send a **remote lock or wipe**, which runs the next time the laptop connects. With **Microsoft 365/Entra ID**, I'd also **revoke all of Karen's sign-in sessions**, review her sign-in log for unfamiliar locations, and re-register her MFA if the laptop held an authenticator.
- **Follow-up plan if it's found / not found:** **Found:** don't put it straight back into service. Check it in, mark it In Repair, wipe and reimage it, then Ready to Deploy, and note who returned it and when. **Not found after 30 days:** set `BPF-0003` to **Retired** with the note "not recovered, AST-004", and keep the record for the audit trail. I closed the ticket with an internal note scheduling the 30-day review.
- **Reply to Karen:**
  > Hi Karen, your account is secured: we've reset your password and given you a temporary one by phone, and you'll choose a new one when you next sign in. Your replacement laptop is ready (asset tag BPF-0010). If Metrolinx finds your old laptop, please let us know right away so we can collect it and wipe it before it's used again. If it isn't found within 30 days, I'll close out its record. Thanks, Eric (IT Support)

<details><summary>Hint</summary>

Security first, paperwork second. Reset Karen's AD password (verify identity on the call), so cached credentials on the laptop are useless to anyone who finds it, and note any other accounts she used on it. In Snipe-IT, set `BPF-0003` to **Lost/Stolen** with a note (date, where, ticket number); don't delete it, because the history matters. With BitLocker the disk is unreadable without the key; with MDM you'd send a remote lock/wipe. Give her a spare (`BPF-0011` if repaired) and set a reminder to retire the record after 30 days if it isn't found.

</details>

---

## AST-006: The inventory script found a mismatch

| Field | Value |
|---|---|
| Reported by | Internal (found by `Sync-BayviewSnipeAsset`) |
| Help topic / SLA | Hardware · Standard |
| Priority | Low |
| osTicket | #723455 · ✅ Resolved |
| Asset | `BPF-0013` (CLIENT01) |

**Lab setup:** in Snipe-IT, edit CLIENT01's asset and change one character of its **serial number** (simulating a typo during manual entry). Run `Sync-BayviewSnipeAsset`.

**Write-up**

- **What the script reported:** I changed the last character of `BPF-0013`'s serial from `…f9 9e` to `…f9 9f` and ran `Get-BayviewInventory | Sync-BayviewSnipeAsset` on DC01. DC01 came back **Updated**, and CLIENT01 came back **Conflict**: *"No asset has serial 'VMware-56 4d 5a c1 4f dc ad de-a6 82 0d 18 8c 1f f9 9e', but BPF-0013 is named CLIENT01 with serial '…f9 9f'. Nothing changed. Confirm the real serial on the computer, correct the record, then sync again."* Snipe-IT's history confirms that the run updated only DC01 (`BPF-0014`) and left `BPF-0013` untouched, and the asset count stayed at 14. I logged the conflict as an internal ticket with the script's message as the description.
- **How you confirmed which record was correct:** I asked the hardware rather than trusting either record: `Get-CimInstance Win32_BIOS -ComputerName CLIENT01 | Select-Object SerialNumber` returned `…f9 9e`, the same as the script. The serial is burned into the firmware, so the machine is the source of truth for hardware facts. The Snipe-IT history also showed exactly when the serial had been edited and by which account.
- **Fix:** I corrected `BPF-0013`'s serial to the exact BIOS value (copied, not retyped) and added the note *"AST-006, osTicket #723455: serial corrected to match BIOS (typo in manual entry)."* Re-running the sync gave **Updated** for both computers, still 14 assets with 14 unique serials. I resolved the ticket with the cause, the verification and the result.
- **Why the script flags instead of creating a new asset:** If it had created a new asset whenever a serial wasn't found, one typo would have produced a **duplicate CLIENT01** with an empty history. The real record, with its check-out history, notes and ticket links (like AST-003's), would then go stale while the copy collected the updates, and reports and audits would count the PC twice. A name match with a different serial is ambiguous: it could be a typo, a replaced motherboard, or a reused name. A person should decide which, so the script stops, explains, and changes nothing. *The machine is the source of truth for hardware facts; people are the source of truth for who has it and where it is.*

<details><summary>Hint</summary>

The script finds no asset with CLIENT01's real serial, but an existing asset named CLIENT01, so it should **flag a conflict** rather than create a duplicate. Confirm the real serial from the machine itself (`Get-CimInstance Win32_BIOS -ComputerName CLIENT01`), correct the record in Snipe-IT, re-run the sync: one asset, updated. Lesson: the machine is the source of truth for hardware facts; people are the source of truth for who has it.

</details>

---

## Stretch tickets (optional)

Not part of the core project. Each one is self-contained, so you can come back to them any time. They don't depend on each other, but AST-008 changes licence seats and AST-007 retires `BPF-0012`.

---

## AST-005: "What equipment does Production have?" (stretch)

| Field | Value |
|---|---|
| Reported by | Mike Kowalski (Production Supervisor) |
| Help topic / SLA | Hardware · Standard |
| Priority | Low |

**User's words:** "I'm doing my budget for next year. Can you send me a list of all the computers and devices Production uses, and which ones are out of warranty?"

**Write-up**

- **How the list was produced:**
- **Out-of-warranty items found:**
- **What you sent (format) and any recommendation:**

<details><summary>Hint</summary>

Reports → **Custom Asset Report**: choose location Shop Floor plus anything checked out to Production staff, include purchase date, warranty and warranty expiry columns, export CSV. Old items (2019 OptiPlex) are out of warranty. Attach the CSV to the ticket reply and summarize it in two lines: count, and what should be replaced next year.

</details>

---

## AST-007: Retire an old PC (stretch)

| Field | Value |
|---|---|
| Reported by | Karen Walsh (General Manager) |
| Help topic / SLA | Hardware · Standard |
| Priority | Low |

**User's words:** "There's an old desktop in the storage room taking up space. Can we get rid of it?"

**Lab setup:** none. It's `BPF-0012` (OptiPlex 7070, bought 2019).

**Write-up**

- **Checks before disposal:**
- **Data destruction method and record:**
- **Asset record changes:**
- **AD / other clean-up:**

<details><summary>Hint</summary>

Check it's not checked out and nobody needs data from it. Data destruction: wipe the drive (e.g. a full-overwrite tool or vendor secure erase) or remove the drive and have it shredded by an e-waste recycler that gives a **certificate of destruction**. Record the method, date and certificate number in the asset notes, set status **Retired** (archived), and note the disposal vendor. If the PC still had an AD computer object, disable and then delete it. Don't delete the asset record; audits need the history.

</details>

---

## AST-008: "One more AutoCAD licence, please" (stretch)

| Field | Value |
|---|---|
| Reported by | Mike Kowalski (Production Supervisor) |
| Help topic / SLA | Software Request · Standard |

**User's words:** "Aisha needs AutoCAD LT to read drawings. Can you install it on her PC?"

**Lab setup:** `AutoCAD LT` has 3 seats; give the third seat to someone first so all 3 are used.

**Write-up**

- **What Snipe-IT showed about seats:**
- **Options considered (free up a seat, buy one, free viewer):**
- **Approval obtained:**
- **Reply to Mike:**

<details><summary>Hint</summary>

All seats are assigned, so installing it would put the company out of licence compliance. Check whether anyone assigned a seat has stopped using it (free it and reassign). If not, it's a purchase that needs Karen's approval. Mention a cheaper option: if Aisha only needs to **view** drawings, a free DWG viewer may be enough. Keep the ticket open, pending approval, rather than installing first.

</details>
