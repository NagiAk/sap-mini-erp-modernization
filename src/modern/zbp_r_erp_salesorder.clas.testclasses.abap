CLASS ltc_missing_stock DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS same_product_is_summed FOR TESTING.
    METHODS enough_stock_passes FOR TESTING.
    METHODS no_stock_record_fails FOR TESTING.
    METHODS no_items_fails FOR TESTING.
ENDCLASS.


CLASS ltc_missing_stock IMPLEMENTATION.

  METHOD same_product_is_summed.
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>missing_stock( items = VALUE #( ( product = 'P0001' quantity = 3 )
                                                           ( product = 'P0001' quantity = 3 ) )
                                           stock = VALUE #( ( product = 'P0001' quantity = 5 ) ) )
      exp = `Not enough stock for P0001` ).
  ENDMETHOD.

  METHOD enough_stock_passes.
    cl_abap_unit_assert=>assert_initial(
      lhc_salesorder=>missing_stock( items = VALUE #( ( product = 'P0001' quantity = 2 )
                                                     ( product = 'P0002' quantity = 4 ) )
                                     stock = VALUE #( ( product = 'P0001' quantity = 2 )
                                                      ( product = 'P0002' quantity = 9 ) ) ) ).
  ENDMETHOD.

  METHOD no_stock_record_fails.
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>missing_stock( items = VALUE #( ( product = 'P0009' quantity = 1 ) )
                                           stock = VALUE #( ) )
      exp = `Not enough stock for P0009` ).
  ENDMETHOD.

  METHOD no_items_fails.
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>missing_stock( items = VALUE #( ) stock = VALUE #( ) )
      exp = `Order has no items` ).
  ENDMETHOD.

ENDCLASS.
