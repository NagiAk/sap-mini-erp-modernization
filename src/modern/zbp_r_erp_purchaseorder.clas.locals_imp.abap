CLASS lhc_purchaseorder DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR PurchaseOrder RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE PurchaseOrder.

    METHODS earlynumbering_cba_items FOR NUMBERING
      IMPORTING entities FOR CREATE PurchaseOrder\_Items.

    METHODS setdefaults FOR DETERMINE ON MODIFY
      IMPORTING keys FOR PurchaseOrder~setDefaults.

    METHODS validatesupplier FOR VALIDATE ON SAVE
      IMPORTING keys FOR PurchaseOrder~validateSupplier.
ENDCLASS.


CLASS lhc_purchaseorder IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create = if_abap_behv=>auth-allowed
                      %update = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_po_h FIELDS MAX( po_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid          = entity-%cid
                      PurchaseOrder = |PO{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-purchaseorder.
    ENDLOOP.
  ENDMETHOD.


  METHOD earlynumbering_cba_items.
    READ ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY PurchaseOrder BY \_Items
      FIELDS ( PurchaseOrderItem ) WITH CORRESPONDING #( entities )
      RESULT DATA(existing).

    LOOP AT entities INTO DATA(entity).
      DATA(last) = REDUCE i( INIT m = 0
                             FOR e IN existing WHERE ( PurchaseOrder = entity-PurchaseOrder )
                             NEXT m = nmax( val1 = m val2 = CONV i( e-PurchaseOrderItem ) ) ).
      LOOP AT entity-%target INTO DATA(target).
        last += 10.
        APPEND VALUE #( %cid              = target-%cid
                        PurchaseOrder     = entity-PurchaseOrder
                        PurchaseOrderItem = last ) TO mapped-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD setdefaults.
    READ ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY PurchaseOrder FIELDS ( Supplier ) WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    SELECT supplier_id, currency FROM zerp_supplier
      FOR ALL ENTRIES IN @orders
      WHERE supplier_id = @orders-Supplier
      INTO TABLE @DATA(suppliers).

    MODIFY ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY PurchaseOrder UPDATE FIELDS ( OrderDate Status Currency CreatedBy )
      WITH VALUE #( FOR o IN orders ( %tky      = o-%tky
                                      OrderDate = cl_abap_context_info=>get_system_date( )
                                      Status    = 'O'
                                      Currency  = VALUE #( suppliers[ supplier_id = o-Supplier ]-currency OPTIONAL )
                                      CreatedBy = cl_abap_context_info=>get_user_technical_name( ) ) ).
  ENDMETHOD.


  METHOD validatesupplier.
    READ ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY PurchaseOrder FIELDS ( Supplier ) WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    SELECT supplier_id FROM zerp_supplier
      FOR ALL ENTRIES IN @orders
      WHERE supplier_id = @orders-Supplier
      INTO TABLE @DATA(found).

    LOOP AT orders INTO DATA(order).
      IF line_exists( found[ supplier_id = order-Supplier ] ).
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = order-%tky ) TO failed-purchaseorder.
      APPEND VALUE #( %tky              = order-%tky
                      %element-Supplier = if_abap_behv=>mk-on
                      %msg              = new_message_with_text( text = |Supplier { order-Supplier } not found| ) )
        TO reported-purchaseorder.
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
    READ ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY Item FIELDS ( Product ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    SELECT product_id, base_unit, purchase_price, currency FROM zerp_product
      FOR ALL ENTRIES IN @items
      WHERE product_id = @items-Product
      INTO TABLE @DATA(products).

    MODIFY ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY Item UPDATE FIELDS ( Unit UnitPrice Currency )
      WITH VALUE #( FOR i IN items
                    LET p = VALUE #( products[ product_id = i-Product ] OPTIONAL ) IN
                    ( %tky      = i-%tky
                      Unit      = p-base_unit
                      UnitPrice = p-purchase_price
                      Currency  = p-currency ) ).
  ENDMETHOD.


  METHOD validateitem.
    READ ENTITIES OF zr_erp_purchaseorder IN LOCAL MODE
      ENTITY Item FIELDS ( Product Quantity ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    SELECT product_id FROM zerp_product
      FOR ALL ENTRIES IN @items
      WHERE product_id = @items-Product
      INTO TABLE @DATA(found).

    LOOP AT items INTO DATA(item).
      DATA(error) = COND string(
        WHEN NOT line_exists( found[ product_id = item-Product ] ) THEN |Product { item-Product } not found|
        WHEN item-Quantity <= 0 THEN |Item { item-PurchaseOrderItem }: quantity must be greater than 0| ).
      IF error IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = item-%tky ) TO failed-item.
      APPEND VALUE #( %tky = item-%tky %msg = new_message_with_text( text = error ) ) TO reported-item.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
