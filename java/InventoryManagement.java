/*
 * Inventory Management Batch System
 * Java migration of INVMGMT.cbl (COBOL)
 *
 * Original COBOL business logic preserved exactly:
 *   - Load inventory master records
 *   - Apply daily transactions (R = receipt / stock in, I = issue / stock out)
 *   - Reject transactions referencing unknown item codes
 *   - Flag items that have fallen below their reorder level
 *   - Compute total inventory value
 *   - Produce a formatted management report
 *
 * Author: Fernando Fraga Vega
 */

import java.io.BufferedReader;
import java.io.FileReader;
import java.io.IOException;
import java.io.FileWriter;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.ArrayList;
import java.util.Map;

public class InventoryManagement {

    static class InventoryItem {
        String itemCode;
        String description;
        int qtyOnHand;
        int reorderLevel;
        BigDecimal unitCost;

        InventoryItem(String itemCode, String description, int qtyOnHand,
                      int reorderLevel, BigDecimal unitCost) {
            this.itemCode = itemCode;
            this.description = description;
            this.qtyOnHand = qtyOnHand;
            this.reorderLevel = reorderLevel;
            this.unitCost = unitCost;
        }

        boolean isBelowReorderLevel() {
            return qtyOnHand < reorderLevel;
        }

        BigDecimal lineValue() {
            return unitCost.multiply(BigDecimal.valueOf(qtyOnHand))
                    .setScale(2, RoundingMode.HALF_UP);
        }
    }

    static class Transaction {
        String itemCode;
        char transType; // 'R' = receipt, 'I' = issue
        int qty;

        Transaction(String itemCode, char transType, int qty) {
            this.itemCode = itemCode;
            this.transType = transType;
            this.qty = qty;
        }
    }

    static class ProcessingResult {
        List<InventoryItem> items;
        int transactionsApplied = 0;
        int transactionsRejected = 0;
        int lowStockCount = 0;
        BigDecimal totalInventoryValue = BigDecimal.ZERO;
    }

    /** Fixed-width parser mirroring the COBOL FD MASTER-FILE layout:
     *  item_code(6) description(20) qty(6) reorder(6) unit_cost(7, implied 2 decimals)
     */
    static Map<String, InventoryItem> loadMaster(String path) throws IOException {
        Map<String, InventoryItem> items = new LinkedHashMap<>();
        try (BufferedReader reader = new BufferedReader(new FileReader(path))) {
            String line;
            while ((line = reader.readLine()) != null) {
                if (line.trim().isEmpty()) continue;
                String itemCode = line.substring(0, 6).trim();
                String description = line.substring(6, 26).trim();
                int qty = Integer.parseInt(line.substring(26, 32));
                int reorder = Integer.parseInt(line.substring(32, 38));
                int costCents = Integer.parseInt(line.substring(38, 45));
                BigDecimal unitCost = BigDecimal.valueOf(costCents, 2);
                items.put(itemCode,
                        new InventoryItem(itemCode, description, qty, reorder, unitCost));
            }
        }
        return items;
    }

    /** Fixed-width parser mirroring FD TRANS-FILE: item_code(6) type(1) qty(6) */
    static List<Transaction> loadTransactions(String path) throws IOException {
        List<Transaction> transactions = new ArrayList<>();
        try (BufferedReader reader = new BufferedReader(new FileReader(path))) {
            String line;
            while ((line = reader.readLine()) != null) {
                if (line.trim().isEmpty()) continue;
                String itemCode = line.substring(0, 6).trim();
                char transType = line.charAt(6);
                int qty = Integer.parseInt(line.substring(7, 13));
                transactions.add(new Transaction(itemCode, transType, qty));
            }
        }
        return transactions;
    }

    static ProcessingResult applyTransactions(Map<String, InventoryItem> items,
                                               List<Transaction> transactions) {
        ProcessingResult result = new ProcessingResult();
        result.items = new ArrayList<>(items.values());

        for (Transaction t : transactions) {
            InventoryItem item = items.get(t.itemCode);
            if (item == null) {
                result.transactionsRejected++;
                continue;
            }

            if (t.transType == 'R') {
                item.qtyOnHand += t.qty;
            } else if (t.transType == 'I') {
                if (t.qty <= item.qtyOnHand) {
                    item.qtyOnHand -= t.qty;
                } else {
                    item.qtyOnHand = 0;
                }
            }
            // unrecognised type: silently skipped (matches COBOL WHEN OTHER)

            result.transactionsApplied++;
        }

        for (InventoryItem item : items.values()) {
            result.totalInventoryValue = result.totalInventoryValue.add(item.lineValue());
            if (item.isBelowReorderLevel()) {
                result.lowStockCount++;
            }
        }

        return result;
    }

    static String renderReport(ProcessingResult result) {
        StringBuilder sb = new StringBuilder();
        String sep = "=".repeat(52);
        sb.append(sep).append("\n");
        sb.append("        INVENTORY MANAGEMENT SYSTEM - STATUS REPORT\n");
        sb.append(sep).append("\n\n");
        sb.append("ITEM   DESCRIPTION           QTY    REORDER  STATUS\n");
        sb.append("-".repeat(52)).append("\n");

        for (InventoryItem item : result.items) {
            String status = item.isBelowReorderLevel() ? "*** REORDER ***" : "OK";
            sb.append(String.format("%-6s %-20s%7d %8d  %s%n",
                    item.itemCode, item.description, item.qtyOnHand,
                    item.reorderLevel, status));
        }

        sb.append("\n").append("-".repeat(52)).append("\n");
        sb.append(String.format("TOTAL ITEMS PROCESSED  : %4d%n", result.items.size()));
        sb.append(String.format("TRANSACTIONS APPLIED   : %4d%n", result.transactionsApplied));
        sb.append(String.format("TRANSACTIONS REJECTED  : %4d (unknown item code)%n",
                result.transactionsRejected));
        sb.append(String.format("ITEMS BELOW REORDER LVL: %4d%n", result.lowStockCount));
        sb.append(String.format("TOTAL INVENTORY VALUE  : $%,.2f%n", result.totalInventoryValue));
        sb.append(sep).append("\n");

        return sb.toString();
    }

    public static void main(String[] args) throws IOException {
        String masterPath = "../cobol/data/INVMAST.DAT";
        String transPath = "../cobol/data/INVTRAN.DAT";

        Map<String, InventoryItem> items = loadMaster(masterPath);
        List<Transaction> transactions = loadTransactions(transPath);
        ProcessingResult result = applyTransactions(items, transactions);
        String report = renderReport(result);

        System.out.print(report);

        try (FileWriter writer = new FileWriter("INVRPT_java.txt")) {
            writer.write(report);
        }
    }
}
