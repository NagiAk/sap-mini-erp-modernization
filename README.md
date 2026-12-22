# sap-mini-erp-modernization
Mini ERP built twice in ABAP: legacy code vs. modern S/4HANA clean core (RAP, CDS, Fiori)

The same order-to-cash and procure-to-pay processes run on the same tables twice. The legacy side has the bugs that old ECC code tends to have; the modern side fixes each one, and the table below pairs them up.

```mermaid
flowchart LR
  subgraph O2C[Order to cash]
    SO[Sales order] --> DL[Delivery] --> IV[Invoice] --> PY[Payment]
    IV --> DN[Dunning]
  end
  subgraph P2P[Procure to pay]
    RO[Reorder] --> PO[Purchase order] --> GR[Goods receipt] --> SI[Supplier invoice] --> SP[Supplier payment]
  end
  DL -- stock out --> ST[(Stock)]
  GR -- stock in --> ST
  ST -- low stock --> RO
```

## What's in here

`src/shared` holds the tables and a test data class (`ZCL_ERP_TEST_DATA`, run with F9).

`src/legacy` is written the way a lot of old ECC code looks: reports, FORM routines, header lines, `MAX + 1` numbering, a commit per row.

- `ZERP_LEG_ORDER_UPLOAD` reads orders from a CSV file
- `ZERP_LEG_DELIVERY` is the nightly delivery run
- `ZERP_LEG_INVOICE` bills every open delivery
- `ZERP_LEG_DUNNING` sends reminders for overdue invoices
- `ZERP_LEG_PAYMENT` posts incoming payments from the bank statement file
- `ZERP_LEG_REORDER` creates requisitions and purchase orders for low stock
- `ZERP_LEG_GOODS_RECEIPT` posts goods receipts from the warehouse scanner file
- `ZERP_LEG_SUPPLIER_INVOICE` posts supplier invoices with a three-way match
- `ZERP_LEG_SUPPLIER_PAYMENT` is the daily supplier payment run

`src/modern` does the same jobs on ABAP Cloud with managed RAP business objects on the same tables.

- `ZR_ERP_SALESORDER` / `ZC_ERP_SALESORDER` with the service `ZUI_ERP_SALESORDER`
- `ZCL_ERP_ORDER_UPLOAD` pushes the same CSV through EML
- `ZCL_ERP_DELIVERY_RUN` calls the `deliver` action for every new order
- `ZR_ERP_INVOICE` / `ZC_ERP_INVOICE` with the service `ZUI_ERP_INVOICE`, pricing in `ZCL_ERP_INVOICE_CALC`
- `ZCL_ERP_INVOICE_RUN` creates an invoice for every open delivery
- `ZCL_ERP_DUNNING_RUN` calls the `dun` action on every overdue invoice
- `ZR_ERP_PAYMENT` with `ZCL_ERP_PAYMENT_UPLOAD` posting the same bank statement through EML
- `ZR_ERP_PURCHASEORDER` / `ZC_ERP_PURCHASEORDER` with the service `ZUI_ERP_PURCHASEORDER`
- `ZCL_ERP_REORDER_RUN` orders low stock straight into purchase orders, proposals in `ZCL_ERP_REORDER_CALC`
- `ZR_ERP_GOODSRECEIPT` with `ZCL_ERP_GOODS_RECEIPT_UPLOAD` posting the same scanner file through EML
- `ZR_ERP_SUPPLIERINVOICE` with `ZCL_ERP_SUPPL_INVOICE_UPLOAD`, matching in `ZCL_ERP_RECEIPT_CALC`
- `ZCL_ERP_SUPPL_PAYMENT_RUN` calls the `pay` action on every invoice that is due or still inside its discount window
- A blocked supplier invoice is approved with the `release` action in the Fiori app

Both sides keep the same codes and id formats, so the legacy delivery run also picks up orders created by the modern side.

## Legacy bug, modern fix

| Legacy | Modern |
|---|---|
| Unknown product keeps the previous product's price | `validateItem` rejects the order |
| Unreadable quantity becomes an item with quantity 0 | `validateItem` rejects it |
| Unit `ST` and currency `EUR` hardcoded | taken from product and customer master |
| Commit per item, half-saved orders | one `COMMIT ENTITIES` per order, all or nothing |
| Stock checked per item, two lines of the same product can push it negative | quantities summed per product before the check |
| Missing stock record reads the previous product's stock | treated as zero |
| Invoice priced from today's product master, not the order | price taken from the order item |
| Customer class without a discount entry gets the previous customer's discount | no entry means no discount |
| Tax rounded per item, so totals drift by cents | tax rounded once on the invoice total |
| Dunning thresholds checked in the wrong order, levels 2 and 3 never happen | highest level the days allow |
| Days overdue counted from the invoice date | counted from the due date |
| Invoices that are already paid still get reminders | paid invoices are skipped |
| Payment for an unknown invoice is booked on the previous invoice | rejected |
| Invoice only marked paid when one payment equals the total, partial payments never close it | marked paid once the payments cover the total |
| Same bank statement line posted twice | bank reference checked, duplicate rejected |
| `AT NEW supplier_id` also fires on every product change, one purchase order per line | one purchase order per supplier |
| Open purchase orders ignored, the same product is reordered every night | open quantity counts as stock |
| Products without a stock record are never reordered | treated as zero stock |
| Product without a supplier gets a purchase order with a blank supplier | skipped |
| Purchase order currency hardcoded to EUR | taken from the supplier |
| More received than ordered is accepted | receipts above the open quantity are rejected |
| Purchase order closed after the first receipt, even a partial one | closed once every item is fully received |
| Missing stock record, the receipt lands on the previous product's stock | stock record created |
| Unknown purchase order item, the receipt is booked on the previous item | rejected |
| Invoice quantity compared with the ordered quantity, goods never received get paid | compared with received minus already invoiced |
| Price tolerance applied as 2 EUR instead of 2 % | tolerance in percent |
| Same supplier invoice posted twice | supplier reference checked, duplicate rejected |
| Blocked supplier invoices get paid | only open invoices can be paid |
| Only invoices due exactly today are paid, a skipped day is never caught up | everything due up to today |
| Cash discount always taken, even when paying on the due date | discount only inside the supplier's discount days, paid early to get it |

## Running the modern side

1. Pull the repo with abapGit and activate everything.
2. Create service bindings on `ZUI_ERP_SALESORDER`, `ZUI_ERP_INVOICE` (invoices and payments) and `ZUI_ERP_PURCHASEORDER` (purchase orders, goods receipts, supplier invoices), OData V4 UI, publish them, and preview.
3. Run `ZCL_ERP_TEST_DATA`, then `ZCL_ERP_ORDER_UPLOAD`, `ZCL_ERP_DELIVERY_RUN`, `ZCL_ERP_INVOICE_RUN`, `ZCL_ERP_PAYMENT_UPLOAD`, `ZCL_ERP_DUNNING_RUN`, `ZCL_ERP_REORDER_RUN`, `ZCL_ERP_GOODS_RECEIPT_UPLOAD`, `ZCL_ERP_SUPPL_INVOICE_UPLOAD` and `ZCL_ERP_SUPPL_PAYMENT_RUN` with F9.
4. Run the unit tests with Ctrl+Shift+F10 on the package. The calculation classes are pure logic; the sales order tests run the BO through EML on CDS and SQL test doubles.
