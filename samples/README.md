# samples/

`assets-import.csv` is a **fictional** fleet for Bayview Precision Fabrication: 12 assets (`BPF-0001` to `BPF-0012`) imported in RUNBOOK Phase 3.2. Serial numbers start with `LAB-` so they can never be mistaken for real hardware. DC01 and CLIENT01 are **not** in this file; the inventory script adds them in Phase 6 with their real (VMware) serials.

| Tag | Used in |
|---|---|
| `BPF-0003` (Karen's laptop) | AST-004 lost laptop |
| `BPF-0004`, `BPF-0005`, `BPF-0006` (Shop Floor) | AST-005 Production equipment list (stretch) |
| `BPF-0010` (spare T14) | AST-001 / AST-002 check-out and return |
| `BPF-0011` (in repair) | AST-004 replacement once repaired |
| `BPF-0012` (2019 OptiPlex) | AST-005 out of warranty, AST-007 retirement (both stretch) |

The `Username` column checks assets out to the AD users imported in Phase 3.1, so import users first.
