CLASS zcl_erp_invoice_calc DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_line,
             quantity     TYPE zerp_inv_i-quantity,
             unit_price   TYPE zerp_inv_i-unit_price,
             discount_pct TYPE zerp_inv_i-discount_pct,
             net_amount   TYPE zerp_inv_i-net_amount,
           END OF ty_line,
           tt_lines TYPE STANDARD TABLE OF ty_line WITH EMPTY KEY.

    TYPES: BEGIN OF ty_rates,
             customer_pct TYPE zerp_inv_i-discount_pct,
             qty_limit    TYPE zerp_inv_i-quantity,
             qty_pct      TYPE zerp_inv_i-discount_pct,
             tax_pct      TYPE zerp_inv_i-discount_pct,
           END OF ty_rates.

    TYPES: BEGIN OF ty_totals,
             net   TYPE zerp_inv_h-net_amount,
             tax   TYPE zerp_inv_h-tax_amount,
             gross TYPE zerp_inv_h-gross_amount,
           END OF ty_totals.

    TYPES tt_days TYPE STANDARD TABLE OF i WITH EMPTY KEY.

    CLASS-METHODS calculate
      IMPORTING rates         TYPE ty_rates
      CHANGING  lines         TYPE tt_lines
      RETURNING VALUE(result) TYPE ty_totals.

    CLASS-METHODS dunning_level
      IMPORTING days_overdue  TYPE i
                thresholds    TYPE tt_days
      RETURNING VALUE(result) TYPE zerp_inv_h-dunning_level.

    CLASS-METHODS payment_error
      IMPORTING amount         TYPE zerp_payment-amount
                invoice_status TYPE zerp_inv_h-status
                open_amount    TYPE zerp_inv_h-gross_amount
                duplicate      TYPE abap_bool
      RETURNING VALUE(result)  TYPE string.
ENDCLASS.


CLASS zcl_erp_invoice_calc IMPLEMENTATION.

  METHOD calculate.
    LOOP AT lines REFERENCE INTO DATA(line).
      line->discount_pct = rates-customer_pct.
      IF line->quantity > rates-qty_limit.
        line->discount_pct = line->discount_pct + rates-qty_pct.
      ENDIF.
      line->net_amount = line->quantity * line->unit_price * ( 100 - line->discount_pct ) / 100.
      result-net = result-net + line->net_amount.
    ENDLOOP.

    result-tax = result-net * rates-tax_pct / 100.
    result-gross = result-net + result-tax.
  ENDMETHOD.


  METHOD dunning_level.
    LOOP AT thresholds INTO DATA(threshold).
      IF days_overdue > threshold.
        result = sy-tabix.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD payment_error.
    result = COND #( WHEN duplicate = abap_true   THEN `Bank reference already posted`
                     WHEN invoice_status <> 'O'   THEN `Invoice not found or not open`
                     WHEN amount <= 0             THEN `Amount must be greater than 0`
                     WHEN amount > open_amount    THEN |Amount is more than the open { open_amount }| ).
  ENDMETHOD.

ENDCLASS.
