# Asset Tickets: Bayview Precision Fabrication

Eight asset-management tickets, each logged in osTicket by the requester, worked by me (`emignardi`), with the asset work done in Snipe-IT.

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

**User's words:** "Jordan in Shipping needs a laptop for the dock office. Is there a spare?"

**Lab setup:** none. `BPF-0010` (ThinkPad T14) is Ready to Deploy. (If you've finished the User Lifecycle toolkit, use one of its new hires instead of Jordan.)

**Write-up**

- **How the spare was chosen:**
- **Check-out details (asset, user, location, expected check-in):**
- **Label printed / asset tag confirmed on the device:**
- **Message to the requester:**

<details><summary>Hint</summary>

Filter assets by status **Ready to Deploy** and category Laptop. Check out `BPF-0010` to `jlee`, location Shipping Dock, with a note `AST-001`. Generate the label (Assets → select → Generate Labels) and screenshot it. Mention in the reply that the laptop is now tied to Jordan, and that it's returned to IT if Jordan leaves (sets up AST-002).

</details>

---

## AST-002: Equipment return at offboarding

| Field | Value |
|---|---|
| Reported by | Tom Bergeron (Shipping Coordinator) |
| Help topic / SLA | New Hire / Offboarding · Standard |

**User's words:** "Jordan's last day was Friday. The laptop's on my desk. What do I do with it?"

**Lab setup:** AST-001 done. (Don't offboard `jlee` in AD for this; the asset steps are the point. If you've built the toolkit, pair this with its offboarding test.)

**Write-up**

- **Check-in steps:**
- **Data handling before reuse (what you'd do on real hardware):**
- **Final status and location:**
- **Reply to Tom:**

<details><summary>Hint</summary>

Check in `BPF-0010` with a note (`AST-002, returned by Tom Bergeron`), status **In Repair** until it's wiped and reimaged, then **Ready to Deploy**. On real hardware: back up anything the manager needs, then reset/reimage (Windows "Reset this PC → remove everything" or a reimage), and remove the old device object from AD if the name changes. Thank Tom and tell him it's been collected and logged.

</details>

---

## AST-003: "My computer is really slow"

| Field | Value |
|---|---|
| Reported by | Sarah Chen (Office Administrator) |
| Help topic / SLA | Hardware · Standard |

**User's words:** "My computer has been crawling all week, especially in the afternoon. Can I get a new one?"

**Lab setup:** don't restart CLIENT01 for a few days before this ticket (so uptime is high), then run the inventory sync.

**Write-up**

- **What the inventory data showed (RAM, free disk, last boot):**
- **Theory → test → result:**
- **Fix or recommendation:**
- **Reply to Sarah:**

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

**User's words:** "I think I left my work laptop on the GO train last night. I've called Metrolinx lost and found but nothing yet."

**Lab setup:** none. Karen's laptop is `BPF-0003`.

**Write-up**

- **Immediate security steps (accounts, sessions):**
- **Asset record changes:**
- **What would also happen in a company with BitLocker/MDM:**
- **Follow-up plan if it's found / not found:**

<details><summary>Hint</summary>

Security first, paperwork second. Reset Karen's AD password (verify identity on the call), so cached credentials on the laptop are useless to anyone who finds it, and note any other accounts she used on it. In Snipe-IT, set `BPF-0003` to **Lost/Stolen** with a note (date, where, ticket number); don't delete it, because the history matters. With BitLocker the disk is unreadable without the key; with MDM you'd send a remote lock/wipe. Give her a spare (`BPF-0011` if repaired) and set a reminder to retire the record after 30 days if it isn't found.

</details>

---

## AST-005: "What equipment does Production have?"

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

## AST-006: The inventory script found a mismatch

| Field | Value |
|---|---|
| Reported by | Internal (found by `Sync-BayviewSnipeAsset`) |
| Help topic / SLA | Hardware · Standard |
| Priority | Low |

**Lab setup:** in Snipe-IT, edit CLIENT01's asset and change one character of its **serial number** (simulating a typo during manual entry). Run `Sync-BayviewSnipeAsset`.

**Write-up**

- **What the script reported:**
- **How you confirmed which record was correct:**
- **Fix:**
- **Why the script flags instead of creating a new asset:**

<details><summary>Hint</summary>

The script finds no asset with CLIENT01's real serial, but an existing asset named CLIENT01, so it should **flag a conflict** rather than create a duplicate. Confirm the real serial from the machine itself (`Get-CimInstance Win32_BIOS -ComputerName CLIENT01`), correct the record in Snipe-IT, re-run the sync: one asset, updated. Lesson: the machine is the source of truth for hardware facts; people are the source of truth for who has it.

</details>

---

## AST-007: Retire an old PC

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

## AST-008: "One more AutoCAD licence, please"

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
