CLASS ltc_reserve_stock DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS same_product_is_summed FOR TESTING.
    METHODS enough_stock_passes FOR TESTING.
    METHODS no_stock_record_fails FOR TESTING.
    METHODS no_items_fails FOR TESTING.
    METHODS second_order_sees_reserved_qty FOR TESTING.
ENDCLASS.


CLASS ltc_reserve_stock IMPLEMENTATION.

  METHOD same_product_is_summed.
    DATA(stock) = VALUE lhc_salesorder=>tt_qty( ( product = 'P0001' quantity = 5 ) ).
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>reserve_stock( EXPORTING items = VALUE #( ( product = 'P0001' quantity = 3 )
                                                                     ( product = 'P0001' quantity = 3 ) )
                                           CHANGING  stock = stock )
      exp = `Not enough stock for P0001` ).
  ENDMETHOD.

  METHOD enough_stock_passes.
    DATA(stock) = VALUE lhc_salesorder=>tt_qty( ( product = 'P0001' quantity = 2 )
                                                ( product = 'P0002' quantity = 9 ) ).
    cl_abap_unit_assert=>assert_initial(
      lhc_salesorder=>reserve_stock( EXPORTING items = VALUE #( ( product = 'P0001' quantity = 2 )
                                                               ( product = 'P0002' quantity = 4 ) )
                                     CHANGING  stock = stock ) ).
    cl_abap_unit_assert=>assert_equals( act = stock[ product = 'P0002' ]-quantity exp = 5 ).
  ENDMETHOD.

  METHOD no_stock_record_fails.
    DATA(stock) = VALUE lhc_salesorder=>tt_qty( ).
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>reserve_stock( EXPORTING items = VALUE #( ( product = 'P0009' quantity = 1 ) )
                                           CHANGING  stock = stock )
      exp = `Not enough stock for P0009` ).
  ENDMETHOD.

  METHOD no_items_fails.
    DATA(stock) = VALUE lhc_salesorder=>tt_qty( ).
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>reserve_stock( EXPORTING items = VALUE #( ) CHANGING stock = stock )
      exp = `Order has no items` ).
  ENDMETHOD.

  METHOD second_order_sees_reserved_qty.
    DATA(stock) = VALUE lhc_salesorder=>tt_qty( ( product = 'P0010' quantity = 5 ) ).
    DATA(order) = VALUE lhc_salesorder=>tt_qty( ( product = 'P0010' quantity = 3 ) ).
    cl_abap_unit_assert=>assert_initial( lhc_salesorder=>reserve_stock( EXPORTING items = order CHANGING stock = stock ) ).
    cl_abap_unit_assert=>assert_equals(
      act = lhc_salesorder=>reserve_stock( EXPORTING items = order CHANGING stock = stock )
      exp = `Not enough stock for P0010` ).
  ENDMETHOD.

ENDCLASS.
