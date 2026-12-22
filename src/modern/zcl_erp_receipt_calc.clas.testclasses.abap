CLASS ltc_checks DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS within_open_passes FOR TESTING.
    METHODS lines_are_summed FOR TESTING.
    METHODS unknown_item_fails FOR TESTING.
    METHODS zero_quantity_fails FOR TESTING.
    METHODS empty_receipt_fails FOR TESTING.
    METHODS price_within_tolerance FOR TESTING.
    METHODS price_above_tolerance FOR TESTING.
    METHODS invoiced_more_than_received FOR TESTING.
    METHODS split_lines_add_up FOR TESTING.
    METHODS discount_inside_window FOR TESTING.
    METHODS no_discount_after_window FOR TESTING.
ENDCLASS.


CLASS ltc_checks IMPLEMENTATION.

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

  METHOD price_within_tolerance.
    cl_abap_unit_assert=>assert_initial( zcl_erp_receipt_calc=>block_reason(
      invoiced      = VALUE #( ( po_item = '000010' quantity = 5 price = 102 ) )
      expected      = VALUE #( ( po_item = '000010' quantity = 5 price = 100 ) )
      tolerance_pct = 2 ) ).
  ENDMETHOD.

  METHOD price_above_tolerance.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>block_reason(
              invoiced      = VALUE #( ( po_item = '000010' quantity = 5 price = '102.01' ) )
              expected      = VALUE #( ( po_item = '000010' quantity = 5 price = 100 ) )
              tolerance_pct = 2 )
      exp = `Item 000010: price above order` ).
  ENDMETHOD.

  METHOD invoiced_more_than_received.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>block_reason(
              invoiced      = VALUE #( ( po_item = '000010' quantity = 6 price = 100 ) )
              expected      = VALUE #( ( po_item = '000010' quantity = 5 price = 100 ) )
              tolerance_pct = 2 )
      exp = `Item 000010: invoiced more than received` ).
  ENDMETHOD.

  METHOD discount_inside_window.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>cash_discount( gross         = 1000
                                                 invoice_date  = '20261201'
                                                 pay_date      = '20261211'
                                                 discount_days = 10
                                                 discount_pct  = 2 )
      exp = 20 ).
  ENDMETHOD.

  METHOD no_discount_after_window.
    cl_abap_unit_assert=>assert_initial(
      zcl_erp_receipt_calc=>cash_discount( gross         = 1000
                                           invoice_date  = '20261201'
                                           pay_date      = '20261212'
                                           discount_days = 10
                                           discount_pct  = 2 ) ).
  ENDMETHOD.

  METHOD split_lines_add_up.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_receipt_calc=>block_reason(
              invoiced      = VALUE #( ( po_item = '000010' quantity = 5 price = 100 )
                                       ( po_item = '000010' quantity = 5 price = 100 ) )
              expected      = VALUE #( ( po_item = '000010' quantity = 5 price = 100 ) )
              tolerance_pct = 2 )
      exp = `Item 000010: invoiced more than received` ).
  ENDMETHOD.

ENDCLASS.
