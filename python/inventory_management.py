"""
Inventory Management Batch System
Python migration of INVMGMT.cbl (COBOL)

Original COBOL business logic preserved exactly:
  - Load inventory master records
  - Apply daily transactions (R = receipt / stock in, I = issue / stock out)
  - Reject transactions referencing unknown item codes
  - Flag items that have fallen below their reorder level
  - Compute total inventory value
  - Produce a formatted management report

Author: Fernando Fraga Vega
"""

from dataclasses import dataclass, field
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path


@dataclass
class InventoryItem:
    item_code: str
    description: str
    qty_on_hand: int
    reorder_level: int
    unit_cost: Decimal

    @property
    def below_reorder_level(self) -> bool:
        return self.qty_on_hand < self.reorder_level

    @property
    def line_value(self) -> Decimal:
        return (self.unit_cost * self.qty_on_hand).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )


@dataclass
class Transaction:
    item_code: str
    trans_type: str  # 'R' = receipt, 'I' = issue
    qty: int


@dataclass
class ProcessingResult:
    items: list
    transactions_applied: int = 0
    transactions_rejected: int = 0
    low_stock_count: int = 0
    total_inventory_value: Decimal = field(default_factory=lambda: Decimal("0"))


def load_master(path: Path) -> dict:
    """Fixed-width parser mirroring the COBOL FD MASTER-FILE layout:
    item_code(6) description(20) qty(6) reorder(6) unit_cost(7, implied 2 decimals)
    """
    items = {}
    with open(path, "r") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line.strip():
                continue
            item_code = line[0:6].strip()
            description = line[6:26].strip()
            qty = int(line[26:32])
            reorder = int(line[32:38])
            cost_cents = int(line[38:45])
            unit_cost = Decimal(cost_cents) / Decimal(100)
            items[item_code] = InventoryItem(
                item_code, description, qty, reorder, unit_cost
            )
    return items


def load_transactions(path: Path) -> list:
    """Fixed-width parser mirroring FD TRANS-FILE:
    item_code(6) type(1) qty(6)
    """
    transactions = []
    with open(path, "r") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line.strip():
                continue
            item_code = line[0:6].strip()
            trans_type = line[6:7]
            qty = int(line[7:13])
            transactions.append(Transaction(item_code, trans_type, qty))
    return transactions


def apply_transactions(items: dict, transactions: list) -> ProcessingResult:
    result = ProcessingResult(items=list(items.values()))

    for trans in transactions:
        item = items.get(trans.item_code)
        if item is None:
            result.transactions_rejected += 1
            continue

        if trans.trans_type == "R":
            item.qty_on_hand += trans.qty
        elif trans.trans_type == "I":
            if trans.qty <= item.qty_on_hand:
                item.qty_on_hand -= trans.qty
            else:
                item.qty_on_hand = 0
        # unrecognised transaction type: silently skipped (matches COBOL WHEN OTHER)

        result.transactions_applied += 1

    for item in items.values():
        result.total_inventory_value += item.line_value
        if item.below_reorder_level:
            result.low_stock_count += 1

    return result


def render_report(result: ProcessingResult) -> str:
    lines = []
    sep = "=" * 52
    lines.append(sep)
    lines.append("        INVENTORY MANAGEMENT SYSTEM - STATUS REPORT")
    lines.append(sep)
    lines.append("")
    lines.append("ITEM   DESCRIPTION           QTY    REORDER  STATUS")
    lines.append("-" * 52)

    for item in result.items:
        status = "*** REORDER ***" if item.below_reorder_level else "OK"
        lines.append(
            f"{item.item_code:<6} {item.description:<20}"
            f"{item.qty_on_hand:>7} {item.reorder_level:>8}  {status}"
        )

    lines.append("")
    lines.append("-" * 52)
    lines.append(f"TOTAL ITEMS PROCESSED  : {len(result.items):>4}")
    lines.append(f"TRANSACTIONS APPLIED   : {result.transactions_applied:>4}")
    lines.append(
        f"TRANSACTIONS REJECTED  : {result.transactions_rejected:>4} (unknown item code)"
    )
    lines.append(f"ITEMS BELOW REORDER LVL: {result.low_stock_count:>4}")
    lines.append(f"TOTAL INVENTORY VALUE  : ${result.total_inventory_value:,.2f}")
    lines.append(sep)

    return "\n".join(lines)


def main():
    base = Path(__file__).parent
    master_path = base.parent / "cobol" / "data" / "INVMAST.DAT"
    trans_path = base.parent / "cobol" / "data" / "INVTRAN.DAT"

    items = load_master(master_path)
    transactions = load_transactions(trans_path)
    result = apply_transactions(items, transactions)
    report = render_report(result)

    print(report)

    out_path = base / "INVRPT_python.txt"
    out_path.write_text(report + "\n")


if __name__ == "__main__":
    main()
