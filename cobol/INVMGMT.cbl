      ******************************************************************
      * PROGRAM-ID:  INVMGMT
      * AUTHOR:      Fernando Fraga Vega
      * PURPOSE:     Inventory Management Batch System
      *
      *              Reads an inventory master file and a daily
      *              transaction file (receipts and issues), applies
      *              each transaction to update quantity-on-hand,
      *              flags items that have fallen below their reorder
      *              level, computes total inventory value, and
      *              produces a management report.
      *
      *              Representative of classic mainframe batch
      *              processing patterns: master file update, control
      *              breaks, exception reporting, and summary totals.
      ******************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. INVMGMT.

       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT MASTER-FILE ASSIGN TO "data/INVMAST.DAT"
               ORGANIZATION IS LINE SEQUENTIAL.

           SELECT TRANS-FILE ASSIGN TO "data/INVTRAN.DAT"
               ORGANIZATION IS LINE SEQUENTIAL.

           SELECT REPORT-FILE ASSIGN TO "data/INVRPT.TXT"
               ORGANIZATION IS LINE SEQUENTIAL.

       DATA DIVISION.
       FILE SECTION.

       FD  MASTER-FILE.
       01  MASTER-RECORD.
           05  MST-ITEM-CODE       PIC X(6).
           05  MST-DESCRIPTION     PIC X(20).
           05  MST-QTY-ON-HAND     PIC 9(6).
           05  MST-REORDER-LEVEL   PIC 9(6).
           05  MST-UNIT-COST       PIC 9(5)V99.

       FD  TRANS-FILE.
       01  TRANS-RECORD.
           05  TRN-ITEM-CODE       PIC X(6).
           05  TRN-TYPE            PIC X(1).
      *        'R' = RECEIPT (STOCK IN)  'I' = ISSUE (STOCK OUT)
           05  TRN-QTY             PIC 9(6).

       FD  REPORT-FILE.
       01  REPORT-LINE             PIC X(100).

       WORKING-STORAGE SECTION.
       01  WS-EOF-MASTER           PIC X VALUE 'N'.
       01  WS-EOF-TRANS            PIC X VALUE 'N'.

       01  WS-INVENTORY-TABLE.
           05  WS-ITEM OCCURS 200 TIMES INDEXED BY WS-IDX.
               10  WS-T-ITEM-CODE      PIC X(6).
               10  WS-T-DESCRIPTION    PIC X(20).
               10  WS-T-QTY-ON-HAND    PIC 9(6).
               10  WS-T-REORDER-LEVEL  PIC 9(6).
               10  WS-T-UNIT-COST      PIC 9(5)V99.
       01  WS-ITEM-COUNT            PIC 9(4) VALUE 0.
       01  WS-SEARCH-IDX            PIC 9(4).
       01  WS-FOUND-FLAG            PIC X VALUE 'N'.

       01  WS-TOTAL-INVENTORY-VALUE PIC 9(9)V99 VALUE 0.
       01  WS-LOW-STOCK-COUNT       PIC 9(4) VALUE 0.
       01  WS-TRANS-APPLIED-COUNT   PIC 9(4) VALUE 0.
       01  WS-TRANS-REJECTED-COUNT  PIC 9(4) VALUE 0.

       01  WS-LINE-VALUE.
           05  FILLER               PIC X(100).

       01  WS-DISPLAY-COST          PIC $$$,$$$,$$9.99.
       01  WS-DISPLAY-TOTAL         PIC $$,$$$,$$9.99.

       PROCEDURE DIVISION.

       000-MAIN-CONTROL.
           PERFORM 100-INITIALIZE
           PERFORM 200-LOAD-MASTER-INTO-TABLE
           PERFORM 300-APPLY-TRANSACTIONS
           PERFORM 400-PRODUCE-REPORT
           PERFORM 900-TERMINATE
           STOP RUN.

       100-INITIALIZE.
           OPEN INPUT MASTER-FILE
           OPEN INPUT TRANS-FILE
           OPEN OUTPUT REPORT-FILE.

       200-LOAD-MASTER-INTO-TABLE.
           PERFORM UNTIL WS-EOF-MASTER = 'Y'
               READ MASTER-FILE
                   AT END
                       MOVE 'Y' TO WS-EOF-MASTER
                   NOT AT END
                       ADD 1 TO WS-ITEM-COUNT
                       MOVE MST-ITEM-CODE TO
                           WS-T-ITEM-CODE(WS-ITEM-COUNT)
                       MOVE MST-DESCRIPTION TO
                           WS-T-DESCRIPTION(WS-ITEM-COUNT)
                       MOVE MST-QTY-ON-HAND TO
                           WS-T-QTY-ON-HAND(WS-ITEM-COUNT)
                       MOVE MST-REORDER-LEVEL TO
                           WS-T-REORDER-LEVEL(WS-ITEM-COUNT)
                       MOVE MST-UNIT-COST TO
                           WS-T-UNIT-COST(WS-ITEM-COUNT)
               END-READ
           END-PERFORM
           CLOSE MASTER-FILE.

       300-APPLY-TRANSACTIONS.
           PERFORM UNTIL WS-EOF-TRANS = 'Y'
               READ TRANS-FILE
                   AT END
                       MOVE 'Y' TO WS-EOF-TRANS
                   NOT AT END
                       PERFORM 310-FIND-ITEM-IN-TABLE
                       IF WS-FOUND-FLAG = 'Y'
                           PERFORM 320-APPLY-ONE-TRANSACTION
                           ADD 1 TO WS-TRANS-APPLIED-COUNT
                       ELSE
                           ADD 1 TO WS-TRANS-REJECTED-COUNT
                       END-IF
               END-READ
           END-PERFORM
           CLOSE TRANS-FILE.

       310-FIND-ITEM-IN-TABLE.
           MOVE 'N' TO WS-FOUND-FLAG
           SET WS-IDX TO 1
           PERFORM VARYING WS-IDX FROM 1 BY 1
                   UNTIL WS-IDX > WS-ITEM-COUNT
               IF WS-T-ITEM-CODE(WS-IDX) = TRN-ITEM-CODE
                   MOVE 'Y' TO WS-FOUND-FLAG
                   MOVE WS-IDX TO WS-SEARCH-IDX
                   SET WS-IDX TO WS-ITEM-COUNT
               END-IF
           END-PERFORM.

       320-APPLY-ONE-TRANSACTION.
           EVALUATE TRN-TYPE
               WHEN 'R'
                   ADD TRN-QTY TO WS-T-QTY-ON-HAND(WS-SEARCH-IDX)
               WHEN 'I'
                   IF TRN-QTY <= WS-T-QTY-ON-HAND(WS-SEARCH-IDX)
                       SUBTRACT TRN-QTY FROM
                           WS-T-QTY-ON-HAND(WS-SEARCH-IDX)
                   ELSE
                       MOVE 0 TO WS-T-QTY-ON-HAND(WS-SEARCH-IDX)
                   END-IF
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

       400-PRODUCE-REPORT.
           MOVE "===================================================="
               TO REPORT-LINE
           WRITE REPORT-LINE
           MOVE "        INVENTORY MANAGEMENT SYSTEM - STATUS REPORT"
               TO REPORT-LINE
           WRITE REPORT-LINE
           MOVE "===================================================="
               TO REPORT-LINE
           WRITE REPORT-LINE

           MOVE " "  TO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "ITEM   DESCRIPTION           QTY    REORDER  STATUS"
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE "----------------------------------------------------"
               TO REPORT-LINE
           WRITE REPORT-LINE

           PERFORM VARYING WS-IDX FROM 1 BY 1
                   UNTIL WS-IDX > WS-ITEM-COUNT
               PERFORM 410-WRITE-ITEM-LINE
               COMPUTE WS-TOTAL-INVENTORY-VALUE =
                   WS-TOTAL-INVENTORY-VALUE +
                   (WS-T-QTY-ON-HAND(WS-IDX) * WS-T-UNIT-COST(WS-IDX))
               IF WS-T-QTY-ON-HAND(WS-IDX) < WS-T-REORDER-LEVEL(WS-IDX)
                   ADD 1 TO WS-LOW-STOCK-COUNT
               END-IF
           END-PERFORM

           MOVE WS-TOTAL-INVENTORY-VALUE TO WS-DISPLAY-TOTAL
           MOVE " " TO REPORT-LINE
           WRITE REPORT-LINE
           MOVE "----------------------------------------------------"
               TO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "TOTAL ITEMS PROCESSED : " WS-ITEM-COUNT
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "TRANSACTIONS APPLIED  : " WS-TRANS-APPLIED-COUNT
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "TRANSACTIONS REJECTED : " WS-TRANS-REJECTED-COUNT
               " (unknown item code)"
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "ITEMS BELOW REORDER LVL: " WS-LOW-STOCK-COUNT
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE SPACES TO REPORT-LINE
           STRING "TOTAL INVENTORY VALUE : " WS-DISPLAY-TOTAL
               DELIMITED BY SIZE INTO REPORT-LINE
           WRITE REPORT-LINE
           MOVE "===================================================="
               TO REPORT-LINE
           WRITE REPORT-LINE.

       410-WRITE-ITEM-LINE.
           MOVE SPACES TO REPORT-LINE
           MOVE WS-T-UNIT-COST(WS-IDX) TO WS-DISPLAY-COST
           IF WS-T-QTY-ON-HAND(WS-IDX) < WS-T-REORDER-LEVEL(WS-IDX)
               STRING WS-T-ITEM-CODE(WS-IDX) "  "
                      WS-T-DESCRIPTION(WS-IDX)
                      WS-T-QTY-ON-HAND(WS-IDX)
                      "   "
                      WS-T-REORDER-LEVEL(WS-IDX)
                      "  *** REORDER ***"
                   DELIMITED BY SIZE INTO REPORT-LINE
           ELSE
               STRING WS-T-ITEM-CODE(WS-IDX) "  "
                      WS-T-DESCRIPTION(WS-IDX)
                      WS-T-QTY-ON-HAND(WS-IDX)
                      "   "
                      WS-T-REORDER-LEVEL(WS-IDX)
                      "  OK"
                   DELIMITED BY SIZE INTO REPORT-LINE
           END-IF
           WRITE REPORT-LINE.

       900-TERMINATE.
           CLOSE REPORT-FILE.
