CLASS zcl_erp_receipt_calc DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_qty,
             po_item  TYPE zerp_po_i-item_no,
             quantity TYPE zerp_po_i-quantity,
           END OF ty_qty,
           tt_qty TYPE STANDARD TABLE OF ty_qty WITH NON-UNIQUE KEY po_item.

    TYPES: BEGIN OF ty_match,
             po_item  TYPE zerp_po_i-item_no,
             quantity TYPE zerp_po_i-quantity,
             price    TYPE zerp_po_i-unit_price,
           END OF ty_match,
           tt_match TYPE STANDARD TABLE OF ty_match WITH NON-UNIQUE KEY po_item.

    CLASS-METHODS receipt_error
      IMPORTING received      TYPE tt_qty
                open          TYPE tt_qty
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS block_reason
      IMPORTING invoiced      TYPE tt_match
                expected      TYPE tt_match
                tolerance_pct TYPE zerp_inv_i-discount_pct
      RETURNING VALUE(result) TYPE zerp_sinv_h-block_reason.

    CLASS-METHODS cash_discount
      IMPORTING gross         TYPE zerp_sinv_h-gross_amount
                invoice_date  TYPE d
                pay_date      TYPE d
                discount_days TYPE i
                discount_pct  TYPE zerp_supplier-discount_pct
      RETURNING VALUE(result) TYPE zerp_spayment-discount_amount.
ENDCLASS.


CLASS zcl_erp_receipt_calc IMPLEMENTATION.

  METHOD receipt_error.
    IF received IS INITIAL.
      result = `Receipt has no items`.
      RETURN.
    ENDIF.

    DATA totals TYPE tt_qty.
    LOOP AT received INTO DATA(line).
      IF line-quantity <= 0.
        result = |Item { line-po_item }: quantity must be greater than 0|.
        RETURN.
      ENDIF.
      COLLECT line INTO totals.
    ENDLOOP.

    LOOP AT totals INTO DATA(total).
      IF NOT line_exists( open[ po_item = total-po_item ] ).
        result = |Purchase order item { total-po_item } not found|.
        RETURN.
      ENDIF.
      IF total-quantity > open[ po_item = total-po_item ]-quantity.
        result = |Item { total-po_item }: more than the open { open[ po_item = total-po_item ]-quantity }|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD block_reason.
    DATA totals TYPE tt_qty.
    LOOP AT invoiced INTO DATA(line).
      COLLECT VALUE ty_qty( po_item = line-po_item quantity = line-quantity ) INTO totals.
      DATA(order) = VALUE #( expected[ po_item = line-po_item ] OPTIONAL ).
      IF totals[ po_item = line-po_item ]-quantity > order-quantity.
        result = |Item { line-po_item }: invoiced more than received|.
        RETURN.
      ENDIF.
      IF line-price > order-price * ( 100 + tolerance_pct ) / 100.
        result = |Item { line-po_item }: price above order|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD cash_discount.
    IF pay_date - invoice_date <= discount_days.
      result = gross * discount_pct / 100.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
