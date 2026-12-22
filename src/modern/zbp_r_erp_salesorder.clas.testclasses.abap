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


CLASS ltc_salesorder_bo DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    CLASS-DATA cds_env TYPE REF TO if_cds_test_environment.
    CLASS-DATA sql_env TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS teardown.

    METHODS order_gets_price_and_currency FOR TESTING.
    METHODS unknown_customer_is_rejected FOR TESTING.
    METHODS deliver_reduces_stock FOR TESTING.
    METHODS deliver_fails_without_stock FOR TESTING.

    METHODS seed_new_order
      IMPORTING stock TYPE zerp_stock-quantity.
ENDCLASS.


CLASS ltc_salesorder_bo IMPLEMENTATION.

  METHOD class_setup.
    cds_env = cl_cds_test_environment=>create_for_multiple_cds( i_for_entities = VALUE #(
      ( i_for_entity = 'ZR_ERP_SALESORDER' ) ( i_for_entity = 'ZR_ERP_SALESORDERITEM' ) ) ).
    cds_env->enable_double_redirection( ).
    sql_env = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZERP_CUSTOMER' ) ( 'ZERP_PRODUCT' ) ( 'ZERP_STOCK' ) ( 'ZERP_DLV_H' ) ( 'ZERP_DLV_I' ) ( 'ZERP_STOCK_MOVE' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    cds_env->destroy( ).
    sql_env->destroy( ).
  ENDMETHOD.


  METHOD setup.
    cds_env->clear_doubles( ).
    sql_env->clear_doubles( ).

    DATA customers TYPE STANDARD TABLE OF zerp_customer WITH EMPTY KEY.
    DATA products TYPE STANDARD TABLE OF zerp_product WITH EMPTY KEY.
    customers = VALUE #( ( customer_id = 'C0001' currency = 'EUR' ) ).
    products = VALUE #( ( product_id = 'P0001' base_unit = 'ST' sales_price = 1200 currency = 'EUR' ) ).
    sql_env->insert_test_data( customers ).
    sql_env->insert_test_data( products ).
  ENDMETHOD.


  METHOD teardown.
    ROLLBACK ENTITIES.
  ENDMETHOD.


  METHOD order_gets_price_and_currency.
    MODIFY ENTITIES OF zr_erp_salesorder
      ENTITY SalesOrder
        CREATE FIELDS ( Customer OrderDate )
        WITH VALUE #( ( %cid = 'O' Customer = 'C0001' OrderDate = '20261201' ) )
        CREATE BY \_Items FIELDS ( Product Quantity )
        WITH VALUE #( ( %cid_ref = 'O' %target = VALUE #( ( %cid = 'I' Product = 'P0001' Quantity = 2 ) ) ) )
      MAPPED DATA(mapped).
    COMMIT ENTITIES RESPONSE OF zr_erp_salesorder FAILED DATA(failed).

    cl_abap_unit_assert=>assert_initial( failed ).
    DATA(order_id) = mapped-salesorder[ 1 ]-SalesOrder.
    SELECT SINGLE status, currency FROM zerp_so_h WHERE order_id = @order_id INTO @DATA(head).
    SELECT SINGLE unit, unit_price FROM zerp_so_i WHERE order_id = @order_id INTO @DATA(item).
    cl_abap_unit_assert=>assert_equals( act = head-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = head-currency exp = 'EUR' ).
    cl_abap_unit_assert=>assert_equals( act = item-unit exp = 'ST' ).
    cl_abap_unit_assert=>assert_equals( act = item-unit_price exp = 1200 ).
  ENDMETHOD.


  METHOD unknown_customer_is_rejected.
    MODIFY ENTITIES OF zr_erp_salesorder
      ENTITY SalesOrder
        CREATE FIELDS ( Customer OrderDate )
        WITH VALUE #( ( %cid = 'O' Customer = 'C9999' OrderDate = '20261201' ) )
        CREATE BY \_Items FIELDS ( Product Quantity )
        WITH VALUE #( ( %cid_ref = 'O' %target = VALUE #( ( %cid = 'I' Product = 'P0001' Quantity = 2 ) ) ) ).
    COMMIT ENTITIES RESPONSE OF zr_erp_salesorder FAILED DATA(failed).

    cl_abap_unit_assert=>assert_not_initial( failed-salesorder ).
  ENDMETHOD.


  METHOD deliver_reduces_stock.
    seed_new_order( stock = 5 ).

    MODIFY ENTITIES OF zr_erp_salesorder
      ENTITY SalesOrder EXECUTE deliver FROM VALUE #( ( SalesOrder = 'SO00000001' ) )
      FAILED DATA(failed).
    cl_abap_unit_assert=>assert_initial( failed ).
    COMMIT ENTITIES RESPONSE OF zr_erp_salesorder FAILED DATA(commit_failed).
    cl_abap_unit_assert=>assert_initial( commit_failed ).

    SELECT SINGLE quantity FROM zerp_stock WHERE product_id = 'P0001' INTO @DATA(left).
    SELECT SINGLE status FROM zerp_so_h WHERE order_id = 'SO00000001' INTO @DATA(status).
    SELECT COUNT(*) FROM zerp_dlv_h WHERE order_id = 'SO00000001' INTO @DATA(deliveries).
    cl_abap_unit_assert=>assert_equals( act = left exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = status exp = 'D' ).
    cl_abap_unit_assert=>assert_equals( act = deliveries exp = 1 ).
  ENDMETHOD.


  METHOD deliver_fails_without_stock.
    seed_new_order( stock = 2 ).

    MODIFY ENTITIES OF zr_erp_salesorder
      ENTITY SalesOrder EXECUTE deliver FROM VALUE #( ( SalesOrder = 'SO00000001' ) )
      FAILED DATA(failed).

    cl_abap_unit_assert=>assert_not_initial( failed-salesorder ).
  ENDMETHOD.


  METHOD seed_new_order.
    DATA heads TYPE STANDARD TABLE OF zerp_so_h WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zerp_so_i WITH EMPTY KEY.
    DATA stocks TYPE STANDARD TABLE OF zerp_stock WITH EMPTY KEY.
    heads = VALUE #( ( order_id = 'SO00000001' customer_id = 'C0001' status = 'N' currency = 'EUR' ) ).
    items = VALUE #( ( order_id = 'SO00000001' item_no = '000010' product_id = 'P0001' unit = 'ST' quantity = 3 ) ).
    stocks = VALUE #( ( product_id = 'P0001' base_unit = 'ST' quantity = stock ) ).
    cds_env->insert_test_data( heads ).
    cds_env->insert_test_data( items ).
    sql_env->insert_test_data( stocks ).
  ENDMETHOD.

ENDCLASS.
