CLASS lhc_salesorder DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_qty,
             product  TYPE zerp_stock-product_id,
             quantity TYPE zerp_stock-quantity,
           END OF ty_qty,
           tt_qty TYPE STANDARD TABLE OF ty_qty WITH NON-UNIQUE KEY product.

    CLASS-METHODS reserve_stock
      IMPORTING items         TYPE tt_qty
      CHANGING  stock         TYPE tt_qty
      RETURNING VALUE(result) TYPE string.

  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR SalesOrder RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE SalesOrder.

    METHODS earlynumbering_cba_items FOR NUMBERING
      IMPORTING entities FOR CREATE SalesOrder\_Items.

    METHODS setdefaults FOR DETERMINE ON MODIFY
      IMPORTING keys FOR SalesOrder~setDefaults.

    METHODS validatecustomer FOR VALIDATE ON SAVE
      IMPORTING keys FOR SalesOrder~validateCustomer.

    METHODS deliver FOR MODIFY
      IMPORTING keys FOR ACTION SalesOrder~deliver RESULT result.
ENDCLASS.


CLASS lhc_salesorder IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create         = if_abap_behv=>auth-allowed
                      %update         = if_abap_behv=>auth-allowed
                      %action-deliver = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_so_h FIELDS MAX( order_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid       = entity-%cid
                      SalesOrder = |SO{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-salesorder.
    ENDLOOP.
  ENDMETHOD.


  METHOD earlynumbering_cba_items.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY SalesOrder BY \_Items
      FIELDS ( SalesOrderItem ) WITH CORRESPONDING #( entities )
      RESULT DATA(existing).

    LOOP AT entities INTO DATA(entity).
      DATA(last) = REDUCE i( INIT m = 0
                             FOR e IN existing WHERE ( SalesOrder = entity-SalesOrder )
                             NEXT m = nmax( val1 = m val2 = CONV i( e-SalesOrderItem ) ) ).
      LOOP AT entity-%target INTO DATA(target).
        last += 10.
        APPEND VALUE #( %cid           = target-%cid
                        SalesOrder     = entity-SalesOrder
                        SalesOrderItem = last ) TO mapped-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD setdefaults.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY SalesOrder FIELDS ( Customer ) WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    SELECT customer_id, currency FROM zerp_customer
      FOR ALL ENTRIES IN @orders
      WHERE customer_id = @orders-Customer
      INTO TABLE @DATA(customers).

    MODIFY ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY SalesOrder UPDATE FIELDS ( Status Currency CreatedBy CreatedOn )
      WITH VALUE #( FOR o IN orders ( %tky      = o-%tky
                                      Status    = 'N'
                                      Currency  = VALUE #( customers[ customer_id = o-Customer ]-currency OPTIONAL )
                                      CreatedBy = cl_abap_context_info=>get_user_technical_name( )
                                      CreatedOn = cl_abap_context_info=>get_system_date( ) ) ).
  ENDMETHOD.


  METHOD validatecustomer.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY SalesOrder FIELDS ( Customer ) WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    SELECT customer_id FROM zerp_customer
      FOR ALL ENTRIES IN @orders
      WHERE customer_id = @orders-Customer
      INTO TABLE @DATA(found).

    LOOP AT orders INTO DATA(order).
      IF line_exists( found[ customer_id = order-Customer ] ).
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = order-%tky ) TO failed-salesorder.
      APPEND VALUE #( %tky              = order-%tky
                      %element-Customer = if_abap_behv=>mk-on
                      %msg              = new_message_with_text( text = |Customer { order-Customer } not found| ) )
        TO reported-salesorder.
    ENDLOOP.
  ENDMETHOD.


  METHOD deliver.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY SalesOrder ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(orders)
      ENTITY SalesOrder BY \_Items FIELDS ( Product Quantity ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    DATA stock TYPE tt_qty.
    SELECT product_id AS product, quantity FROM zerp_stock
      FOR ALL ENTRIES IN @items
      WHERE product_id = @items-Product
      INTO TABLE @stock.

    LOOP AT orders INTO DATA(order).
      DATA(error) = COND string( WHEN order-Status <> 'N' THEN |Order { order-SalesOrder } is not new| ).
      IF error IS INITIAL.
        error = reserve_stock( EXPORTING items = VALUE #( FOR i IN items WHERE ( SalesOrder = order-SalesOrder )
                                                          ( product = i-Product quantity = i-Quantity ) )
                               CHANGING  stock = stock ).
      ENDIF.

      IF error IS NOT INITIAL.
        APPEND VALUE #( %tky = order-%tky ) TO failed-salesorder.
        APPEND VALUE #( %tky = order-%tky %msg = new_message_with_text( text = error ) ) TO reported-salesorder.
        CONTINUE.
      ENDIF.

      MODIFY ENTITIES OF zr_erp_salesorder IN LOCAL MODE
        ENTITY SalesOrder UPDATE FIELDS ( Status )
        WITH VALUE #( ( %tky = order-%tky Status = 'D' ) ).

      order-Status = 'D'.
      APPEND VALUE #( %tky = order-%tky %param = order ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD reserve_stock.
    IF items IS INITIAL.
      result = `Order has no items`.
      RETURN.
    ENDIF.

    DATA needed TYPE tt_qty.
    LOOP AT items INTO DATA(item).
      COLLECT item INTO needed.
    ENDLOOP.

    LOOP AT needed INTO DATA(need).
      IF VALUE zerp_stock-quantity( stock[ product = need-product ]-quantity OPTIONAL ) < need-quantity.
        result = |Not enough stock for { need-product }|.
        RETURN.
      ENDIF.
    ENDLOOP.

    LOOP AT needed INTO need.
      stock[ product = need-product ]-quantity = stock[ product = need-product ]-quantity - need-quantity.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


CLASS lhc_item DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS setprice FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Item~setPrice.

    METHODS validateitem FOR VALIDATE ON SAVE
      IMPORTING keys FOR Item~validateItem.
ENDCLASS.


CLASS lhc_item IMPLEMENTATION.

  METHOD setprice.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY Item FIELDS ( Product ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    SELECT product_id, base_unit, sales_price, currency FROM zerp_product
      FOR ALL ENTRIES IN @items
      WHERE product_id = @items-Product
      INTO TABLE @DATA(products).

    MODIFY ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY Item UPDATE FIELDS ( Unit UnitPrice Currency )
      WITH VALUE #( FOR i IN items
                    LET p = VALUE #( products[ product_id = i-Product ] OPTIONAL ) IN
                    ( %tky      = i-%tky
                      Unit      = p-base_unit
                      UnitPrice = p-sales_price
                      Currency  = p-currency ) ).
  ENDMETHOD.


  METHOD validateitem.
    READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
      ENTITY Item FIELDS ( Product Quantity ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    SELECT product_id FROM zerp_product
      FOR ALL ENTRIES IN @items
      WHERE product_id = @items-Product
      INTO TABLE @DATA(found).

    LOOP AT items INTO DATA(item).
      DATA(error) = COND string(
        WHEN NOT line_exists( found[ product_id = item-Product ] ) THEN |Product { item-Product } not found|
        WHEN item-Quantity <= 0 THEN |Item { item-SalesOrderItem }: quantity must be greater than 0| ).
      IF error IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = item-%tky ) TO failed-item.
      APPEND VALUE #( %tky = item-%tky %msg = new_message_with_text( text = error ) ) TO reported-item.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


CLASS lsc_zr_erp_salesorder DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_zr_erp_salesorder IMPLEMENTATION.

  METHOD save_modified.
    DATA(today) = cl_abap_context_info=>get_system_date( ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).

    LOOP AT update-salesorder INTO DATA(delivered) WHERE %control-Status = if_abap_behv=>mk-on AND Status = 'D'.
      READ ENTITIES OF zr_erp_salesorder IN LOCAL MODE
        ENTITY SalesOrder FIELDS ( Customer ) WITH VALUE #( ( %tky = delivered-%tky ) )
        RESULT DATA(orders)
        ENTITY SalesOrder BY \_Items ALL FIELDS WITH VALUE #( ( %tky = delivered-%tky ) )
        RESULT DATA(items).

      " shortcut: MAX + 1 ids and stock checked without a lock, add an ENQU on ZERP_STOCK and number ranges if runs overlap
      SELECT SINGLE FROM zerp_dlv_h FIELDS MAX( delivery_id ) INTO @DATA(last_delivery).
      DATA(delivery_id) = CONV zerp_dlv_h-delivery_id(
        |DL{ CONV i( last_delivery+2(8) ) + 1 WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ).

      INSERT zerp_dlv_h FROM @( VALUE zerp_dlv_h( delivery_id   = delivery_id
                                                  order_id      = delivered-SalesOrder
                                                  customer_id   = orders[ 1 ]-Customer
                                                  delivery_date = today
                                                  status        = 'O' ) ).

      SELECT SINGLE FROM zerp_stock_move FIELDS MAX( move_id ) INTO @DATA(last_move).
      DATA(move_no) = CONV i( last_move+2(8) ).

      LOOP AT items INTO DATA(item).
        move_no += 1.

        INSERT zerp_dlv_i FROM @( VALUE zerp_dlv_i( delivery_id = delivery_id
                                                    item_no     = item-SalesOrderItem
                                                    order_item  = item-SalesOrderItem
                                                    product_id  = item-Product
                                                    unit        = item-Unit
                                                    quantity    = item-Quantity ) ).

        UPDATE zerp_stock SET quantity = quantity - @item-Quantity, last_changed = @today
          WHERE product_id = @item-Product.

        INSERT zerp_stock_move FROM @( VALUE zerp_stock_move( move_id      = |SM{ move_no WIDTH = 8 ALIGN = RIGHT PAD = '0' }|
                                                              product_id   = item-Product
                                                              move_type    = '601'
                                                              unit         = item-Unit
                                                              quantity     = item-Quantity
                                                              move_date    = today
                                                              ref_doc_type = 'DLV'
                                                              ref_doc_id   = delivery_id
                                                              created_by   = user ) ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
