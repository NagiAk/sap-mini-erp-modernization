CLASS ltc_proposals DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS low_stock_is_proposed FOR TESTING.
    METHODS open_orders_count_as_stock FOR TESTING.
    METHODS no_supplier_is_skipped FOR TESTING.
    METHODS sorted_by_supplier FOR TESTING.
ENDCLASS.


CLASS ltc_proposals IMPLEMENTATION.

  METHOD low_stock_is_proposed.
    DATA(result) = zcl_erp_reorder_calc=>proposals( VALUE #(
      ( product_id = 'P0001' supplier_id = 'S0001' stock = 4  reorder_point = 10 reorder_qty = 30 )
      ( product_id = 'P0002' supplier_id = 'S0001' stock = 10 reorder_point = 10 reorder_qty = 30 ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( result ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = result[ 1 ]-product_id exp = 'P0001' ).
  ENDMETHOD.

  METHOD open_orders_count_as_stock.
    cl_abap_unit_assert=>assert_initial( zcl_erp_reorder_calc=>proposals( VALUE #(
      ( product_id = 'P0001' supplier_id = 'S0001' stock = 4 on_order = 30 reorder_point = 10 reorder_qty = 30 ) ) ) ).
  ENDMETHOD.

  METHOD no_supplier_is_skipped.
    cl_abap_unit_assert=>assert_initial( zcl_erp_reorder_calc=>proposals( VALUE #(
      ( product_id = 'P0001' stock = 0 reorder_point = 10 reorder_qty = 30 ) ) ) ).
  ENDMETHOD.

  METHOD sorted_by_supplier.
    DATA(result) = zcl_erp_reorder_calc=>proposals( VALUE #(
      ( product_id = 'P0001' supplier_id = 'S0002' reorder_point = 1 )
      ( product_id = 'P0002' supplier_id = 'S0001' reorder_point = 1 )
      ( product_id = 'P0003' supplier_id = 'S0002' reorder_point = 1 ) ) ).
    cl_abap_unit_assert=>assert_equals( act = VALUE string_table( FOR r IN result ( |{ r-supplier_id }{ r-product_id }| ) )
                                        exp = VALUE string_table( ( `S0001P0002` ) ( `S0002P0001` ) ( `S0002P0003` ) ) ).
  ENDMETHOD.

ENDCLASS.
