# Technical Documentation: Inventory Management Batch System

**Document type:** Legacy system documentation (sample/portfolio piece)
**Prepared by:** Fernando Fraga Vega
**System:** INVMGMT (COBOL batch program)
**Purpose of this document:** demonstrate the type of documentation delivered when
analysing and documenting an undocumented COBOL production system.

---

## 1. Executive Summary

INVMGMT is a COBOL batch program that maintains inventory levels for a
product catalogue. It applies a daily file of stock transactions (receipts
and issues) against a master inventory file, flags items that require
reordering, and produces a management report showing stock status and total
inventory value.

This pattern — **master file + transaction file → updated state + report** —
is one of the most common batch processing patterns found in production
mainframe systems (payroll, billing, claims processing, and inventory
systems all follow variations of it). Documenting it correctly is the first
step before any modernisation or migration effort.

## 2. System Context

| Attribute | Detail |
|---|---|
| Language | COBOL (GnuCOBOL 3.1 / IBM Enterprise COBOL compatible) |
| Execution mode | Batch |
| Inputs | Inventory master file, daily transaction file |
| Outputs | Formatted status report (fixed-width text) |
| Data organisation | Line sequential (fixed-width fields) |
| Estimated run frequency (typical prod equivalent) | Daily, end-of-day batch window |

## 3. Data Structures

### 3.1 Master File Record Layout (`INVMAST.DAT`)

| Field | Picture Clause | Length | Description |
|---|---|---|---|
| MST-ITEM-CODE | PIC X(6) | 6 | Unique item identifier |
| MST-DESCRIPTION | PIC X(20) | 20 | Item description |
| MST-QTY-ON-HAND | PIC 9(6) | 6 | Current stock quantity |
| MST-REORDER-LEVEL | PIC 9(6) | 6 | Minimum quantity threshold |
| MST-UNIT-COST | PIC 9(5)V99 | 7 | Unit cost (2 implied decimals) |

**Total record length: 45 bytes**

### 3.2 Transaction File Record Layout (`INVTRAN.DAT`)

| Field | Picture Clause | Length | Description |
|---|---|---|---|
| TRN-ITEM-CODE | PIC X(6) | 6 | Item being transacted |
| TRN-TYPE | PIC X(1) | 1 | `R` = Receipt, `I` = Issue |
| TRN-QTY | PIC 9(6) | 6 | Transaction quantity |

**Total record length: 13 bytes**

## 4. Business Logic (Process Narrative)

1. **Load phase** — the entire master file is read into an in-memory table
   (`WS-INVENTORY-TABLE`, `OCCURS 200 TIMES`). This is a common pattern for
   master files small enough to fit in working storage, avoiding repeated
   disk I/O during transaction processing.

2. **Transaction application phase** — each transaction record is matched
   against the in-memory table by item code (linear search).
   - If the item code is **not found**, the transaction is **rejected** and
     counted separately. This is a data-integrity safeguard: it prevents
     silent creation of "phantom" inventory records from bad data.
   - If found, and the transaction type is `R` (receipt), the quantity is
     **added** to `QTY-ON-HAND`.
   - If the transaction type is `I` (issue), the quantity is **subtracted**,
     with a floor of zero — the system does not allow negative stock, and
     over-issuance is capped rather than rejected (a business rule worth
     flagging to stakeholders during modernisation, as it may hide
     fulfilment problems).

3. **Reporting phase** — for every item in the table:
   - Its line value (`quantity × unit cost`) is added to a running total.
   - If `QTY-ON-HAND < REORDER-LEVEL`, it is flagged `*** REORDER ***` in
     the report.
   - A formatted report is written summarising item-level status and
     batch-level totals (items processed, transactions applied/rejected,
     items below reorder level, total inventory value).

## 5. Known Characteristics / Modernisation Notes

These are the kind of observations a documentation or migration engagement
surfaces — the value isn't just "what the code does" but "what a team
inheriting this system needs to know before changing it":

- **In-memory table size is hard-capped at 200 items** (`OCCURS 200 TIMES`).
  Any catalogue growth beyond that requires a recompile — a classic
  mainframe scalability constraint worth flagging early in a modernisation
  roadmap.
- **Over-issue transactions are silently capped at zero**, not rejected.
  This is a business-rule decision that should be explicitly confirmed with
  stakeholders before migration, since a modern system might reasonably
  choose to reject over-issuance instead.
- **Unrecognised transaction types are silently skipped** (no receipt or
  issue applied), matched to the `WHEN OTHER` clause. Worth surfacing as
  either an intentional soft-fail or a gap in error handling.
- **No persistence of the updated master file** in this version — in a
  production equivalent, the updated in-memory table would typically be
  rewritten back to the master file at the end of the run. This was
  intentionally scoped out of this sample to keep the demonstration focused
  on the read/process/report cycle most relevant to a documentation
  engagement.

## 6. Sample Output

Running the program against the included sample data produces:

```
====================================================
        INVENTORY MANAGEMENT SYSTEM - STATUS REPORT
====================================================

ITEM   DESCRIPTION           QTY    REORDER  STATUS
----------------------------------------------------
A00123 Widget Standard         170      250  *** REORDER ***
A00456 Widget Deluxe            60      100  *** REORDER ***
...
----------------------------------------------------
TOTAL ITEMS PROCESSED  :    8
TRANSACTIONS APPLIED   :    7
TRANSACTIONS REJECTED  :    1 (unknown item code)
ITEMS BELOW REORDER LVL:    6
TOTAL INVENTORY VALUE  : $3,281.75
====================================================
```

## 7. Migration Notes (COBOL → Python / Java)

Both migrations in this repository preserve the COBOL program's business
logic **exactly** — same field widths, same rounding behaviour, same
transaction rules, same report format — and were verified to produce
byte-for-byte matching totals against the original COBOL output. This is
the standard I hold migration work to: a migrated system that produces
different numbers than the original, even for edge cases like "unknown item
code" or "over-issue", is not a correct migration — it's a rewrite with
undocumented behavioural drift, which is exactly the kind of risk that
makes financial and government institutions cautious about legacy
migration projects in the first place.

| Aspect | COBOL | Python | Java |
|---|---|---|---|
| Fixed-width parsing | Native (FD/PIC clauses) | Manual slicing, explicit | Manual slicing, explicit |
| Decimal precision | `PIC 9(5)V99` (fixed-point) | `Decimal` (arbitrary precision) | `BigDecimal` |
| In-memory table | `OCCURS 200 TIMES` array | Python `dict` | `LinkedHashMap` |
| Best fit for | Existing mainframe environments | Rapid client tooling, scripting, data pipelines | Enterprise systems replacing mainframe cores (bank/insurance standard) |

---

*This document and the accompanying COBOL/Python/Java implementations are a
portfolio sample created to demonstrate documentation and migration
methodology. Data shown is synthetic and does not represent any real
client system.*
