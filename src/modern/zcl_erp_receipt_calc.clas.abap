CLASS zcl_erp_receipt_calc DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_qty,
             po_item  TYPE zerp_po_i-item_no,
             quantity TYPE zerp_po_i-quantity,
           END OF ty_qty,
           tt_qty TYPE STANDARD TABLE OF ty_qty WITH NON-UNIQUE KEY po_item.

    CLASS-METHODS receipt_error
      IMPORTING received      TYPE tt_qty
                open          TYPE tt_qty
      RETURNING VALUE(result) TYPE string.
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

ENDCLASS.
