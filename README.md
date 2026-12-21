# sap-mini-erp-modernization
Mini ERP built twice in ABAP: legacy code vs. modern S/4HANA clean core (RAP, CDS, Fiori)

## What's in here

`src/shared` holds the tables and a test data class (`ZCL_ERP_TEST_DATA`, run with F9).

`src/legacy` is written the way a lot of old ECC code looks: reports, FORM routines, header lines, `MAX + 1` numbering, a commit per row.

- `ZERP_LEG_ORDER_UPLOAD` reads orders from a CSV file
- `ZERP_LEG_DELIVERY` is the nightly delivery run

`src/modern` does the same two jobs on ABAP Cloud with a managed RAP business object on the same tables.

- `ZR_ERP_SALESORDER` / `ZC_ERP_SALESORDER` with the service `ZUI_ERP_SALESORDER`
- `ZCL_ERP_ORDER_UPLOAD` pushes the same CSV through EML
- `ZCL_ERP_DELIVERY_RUN` calls the `deliver` action for every new order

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

## Running the modern side

1. Pull the repo with abapGit and activate everything.
2. Create a service binding on `ZUI_ERP_SALESORDER` (OData V4 UI), publish it, and preview `SalesOrder`.
3. Run `ZCL_ERP_TEST_DATA`, then `ZCL_ERP_ORDER_UPLOAD` and `ZCL_ERP_DELIVERY_RUN` with F9.
