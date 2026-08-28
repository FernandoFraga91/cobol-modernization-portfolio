# COBOL Legacy Documentation & Modernization — Portfolio Sample

**Fernando Fraga Vega** — COBOL/Mainframe Programmer (5+ yrs production experience)
turned Full-Stack Developer. This repository demonstrates my approach to two
services: **legacy system documentation** and **COBOL-to-modern migration**.

## What's in this repo

| Folder | Contents |
|---|---|
| `/cobol` | Original COBOL program (`INVMGMT.cbl`), compiled and tested with GnuCOBOL |
| `/python` | Python migration — identical business logic, verified matching output |
| `/java` | Java migration — identical business logic, verified matching output |
| `/docs` | Full technical documentation, written the way I document client systems |

## The system

A classic mainframe batch pattern: an **Inventory Management System** that
reads a master file, applies daily transactions (receipts and issues),
flags items below their reorder level, and produces a management report —
representative of the master-file/transaction-file/report pattern found
across payroll, billing, claims, and inventory systems in production
COBOL environments.

## Why this matters for a documentation or migration engagement

All three versions (COBOL, Python, Java) were run against the same sample
data and produce **identical output**, down to the cent:

```
TOTAL ITEMS PROCESSED  :    8
TRANSACTIONS APPLIED   :    7
TRANSACTIONS REJECTED  :    1 (unknown item code)
ITEMS BELOW REORDER LVL:    6
TOTAL INVENTORY VALUE  : $3,281.75
```

That's the bar I hold migration work to — a rewrite that quietly changes
behaviour on edge cases (like an over-issue or an unknown item code) is a
liability, not a deliverable. See `/docs/TECHNICAL_DOCUMENTATION.md` for
the full write-up, including the business-rule notes a real documentation
or migration engagement would surface for stakeholders.

## Background

5 years as a COBOL/Mainframe Programmer at Argentina's National Social
Security Administration (ANSES) — COBOL, DB2, VSAM, JCL, SORT, production
support and abend resolution in a high-volume z/OS environment. Currently
based in Australia, ACS-assessed as Developer Programmer (261312) and
Analyst Programmer (261311).

**Available for:**
- Legacy COBOL system documentation
- COBOL → Python / Java migration analysis and execution
- Ongoing mainframe support/consulting

Contact: ferfraga91@gmail.com
