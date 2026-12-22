CLASS ltc_receipt_error DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS within_open_passes FOR TESTING.
    METHODS lines_are_summed FOR TESTING.
    METHODS unknown_item_fails FOR TESTING.
    METHODS zero_quantity_fails FOR TESTING.
    METHODS empty_receipt_fails FOR TESTING.
ENDCLASS.


CLASS ltc_receipt_error IMPLEMENTATION.

  METHOD within_open_passes.
    cl_abap_unit_assert=>assert_initial( zcl_erp_receipt_calc=>receipt_error(
      received = VALUE #( ( po_item = '000010' quantity = 10 ) )
      open     = VALUE #( ( po_item = '000010' quantity = 10 ) ) ) ).
  ENDMETHOD.

  METHOD lines_are_summed.
    cl_abap_unit_assert=>assert_char_cp(
      act = zcl_erp_receipt_calc=>receipt_error(
              received = VALUE #( ( po_item = '000010' quantity = 6 ) ( po_item = '000010' quantity = 6 ) )
              open     = VALUE #( ( po_item = '000010' quantity = 10 ) ) )
      exp = `Item 000010: more than the open*` ).
  ENDMETHOD.

  METHOD unknown_item_fails.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>receipt_error(
              received = VALUE #( ( po_item = '000020' quantity = 1 ) )
              open     = VALUE #( ( po_item = '000010' quantity = 10 ) ) )
      exp = `Purchase order item 000020 not found` ).
  ENDMETHOD.

  METHOD zero_quantity_fails.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>receipt_error(
              received = VALUE #( ( po_item = '000010' quantity = 0 ) )
              open     = VALUE #( ( po_item = '000010' quantity = 10 ) ) )
      exp = `Item 000010: quantity must be greater than 0` ).
  ENDMETHOD.

  METHOD empty_receipt_fails.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>receipt_error( received = VALUE #( ) open = VALUE #( ) )
      exp = `Receipt has no items` ).
  ENDMETHOD.

ENDCLASS.
