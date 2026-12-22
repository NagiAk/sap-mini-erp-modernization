CLASS lhc_goodsreceipt DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR GoodsReceipt RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE GoodsReceipt.

    METHODS earlynumbering_cba_items FOR NUMBERING
      IMPORTING entities FOR CREATE GoodsReceipt\_Items.

    METHODS setdefaults FOR DETERMINE ON MODIFY
      IMPORTING keys FOR GoodsReceipt~setDefaults.

    METHODS validatereceipt FOR VALIDATE ON SAVE
      IMPORTING keys FOR GoodsReceipt~validateReceipt.
ENDCLASS.


CLASS lhc_goodsreceipt IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_gr_h FIELDS MAX( gr_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid         = entity-%cid
                      GoodsReceipt = |GR{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-goodsreceipt.
    ENDLOOP.
  ENDMETHOD.


  METHOD earlynumbering_cba_items.
    LOOP AT entities INTO DATA(entity).
      LOOP AT entity-%target INTO DATA(target).
        APPEND VALUE #( %cid             = target-%cid
                        GoodsReceipt     = entity-GoodsReceipt
                        GoodsReceiptItem = sy-tabix * 10 ) TO mapped-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD setdefaults.
    READ ENTITIES OF zr_erp_goodsreceipt IN LOCAL MODE
      ENTITY GoodsReceipt FIELDS ( PurchaseOrder ) WITH CORRESPONDING #( keys )
      RESULT DATA(receipts).

    SELECT po_id, supplier_id FROM zerp_po_h
      FOR ALL ENTRIES IN @receipts
      WHERE po_id = @receipts-PurchaseOrder
      INTO TABLE @DATA(orders).

    MODIFY ENTITIES OF zr_erp_goodsreceipt IN LOCAL MODE
      ENTITY GoodsReceipt UPDATE FIELDS ( Supplier ReceiptDate CreatedBy )
      WITH VALUE #( FOR r IN receipts ( %tky        = r-%tky
                                        Supplier    = VALUE #( orders[ po_id = r-PurchaseOrder ]-supplier_id OPTIONAL )
                                        ReceiptDate = cl_abap_context_info=>get_system_date( )
                                        CreatedBy   = cl_abap_context_info=>get_user_technical_name( ) ) ).
  ENDMETHOD.


  METHOD validatereceipt.
    READ ENTITIES OF zr_erp_goodsreceipt IN LOCAL MODE
      ENTITY GoodsReceipt FIELDS ( PurchaseOrder ) WITH CORRESPONDING #( keys )
      RESULT DATA(receipts)
      ENTITY GoodsReceipt BY \_Items FIELDS ( PurchaseOrderItem Quantity ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    SELECT po_id FROM zerp_po_h
      FOR ALL ENTRIES IN @receipts
      WHERE po_id = @receipts-PurchaseOrder
        AND status = 'O'
      INTO TABLE @DATA(open_orders).

    SELECT po_id, item_no, quantity - received_qty AS open_qty FROM zerp_po_i
      FOR ALL ENTRIES IN @receipts
      WHERE po_id = @receipts-PurchaseOrder
      INTO TABLE @DATA(open_items).

    LOOP AT receipts INTO DATA(receipt).
      DATA(error) = COND string( WHEN NOT line_exists( open_orders[ po_id = receipt-PurchaseOrder ] )
                                   THEN |Purchase order { receipt-PurchaseOrder } not found or closed| ).
      IF error IS INITIAL.
        error = zcl_erp_receipt_calc=>receipt_error(
          received = VALUE #( FOR i IN items WHERE ( GoodsReceipt = receipt-GoodsReceipt )
                              ( po_item = i-PurchaseOrderItem quantity = i-Quantity ) )
          open     = VALUE #( FOR o IN open_items WHERE ( po_id = receipt-PurchaseOrder )
                              ( po_item = o-item_no quantity = o-open_qty ) ) ).
      ENDIF.
      IF error IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = receipt-%tky ) TO failed-goodsreceipt.
      APPEND VALUE #( %tky = receipt-%tky %msg = new_message_with_text( text = error ) ) TO reported-goodsreceipt.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


CLASS lhc_item DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS setfromorder FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Item~setFromOrder.
ENDCLASS.


CLASS lhc_item IMPLEMENTATION.

  METHOD setfromorder.
    READ ENTITIES OF zr_erp_goodsreceipt IN LOCAL MODE
      ENTITY Item FIELDS ( PurchaseOrderItem ) WITH CORRESPONDING #( keys )
      RESULT DATA(items)
      ENTITY Item BY \_GoodsReceipt FIELDS ( PurchaseOrder ) WITH CORRESPONDING #( keys )
      RESULT DATA(receipts).

    SELECT po_id, item_no, product_id, unit FROM zerp_po_i
      FOR ALL ENTRIES IN @receipts
      WHERE po_id = @receipts-PurchaseOrder
      INTO TABLE @DATA(order_items).

    MODIFY ENTITIES OF zr_erp_goodsreceipt IN LOCAL MODE
      ENTITY Item UPDATE FIELDS ( Product Unit )
      WITH VALUE #( FOR i IN items
                    LET po = VALUE #( receipts[ GoodsReceipt = i-GoodsReceipt ]-PurchaseOrder OPTIONAL )
                        oi = VALUE #( order_items[ po_id = po item_no = i-PurchaseOrderItem ] OPTIONAL ) IN
                    ( %tky = i-%tky Product = oi-product_id Unit = oi-unit ) ).
  ENDMETHOD.

ENDCLASS.


CLASS lsc_zr_erp_goodsreceipt DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_zr_erp_goodsreceipt IMPLEMENTATION.

  METHOD save_modified.
    DATA(today) = cl_abap_context_info=>get_system_date( ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).

    " shortcut: MAX + 1 move ids, add a number range if goods receipts and deliveries run at the same time
    SELECT SINGLE FROM zerp_stock_move FIELDS MAX( move_id ) INTO @DATA(last_move).
    DATA(move_no) = CONV i( last_move+2(8) ).

    LOOP AT create-item INTO DATA(item).
      DATA(po) = create-goodsreceipt[ GoodsReceipt = item-GoodsReceipt ]-PurchaseOrder.

      UPDATE zerp_po_i SET received_qty = received_qty + @item-Quantity
        WHERE po_id = @po
          AND item_no = @item-PurchaseOrderItem.

      UPDATE zerp_stock SET quantity = quantity + @item-Quantity, last_changed = @today
        WHERE product_id = @item-Product.
      IF sy-dbcnt = 0.
        INSERT zerp_stock FROM @( VALUE zerp_stock( product_id   = item-Product
                                                    base_unit    = item-Unit
                                                    quantity     = item-Quantity
                                                    last_changed = today ) ).
      ENDIF.

      move_no += 1.
      INSERT zerp_stock_move FROM @( VALUE zerp_stock_move( move_id      = |SM{ move_no WIDTH = 8 ALIGN = RIGHT PAD = '0' }|
                                                            product_id   = item-Product
                                                            move_type    = '101'
                                                            unit         = item-Unit
                                                            quantity     = item-Quantity
                                                            move_date    = today
                                                            ref_doc_type = 'GR'
                                                            ref_doc_id   = item-GoodsReceipt
                                                            created_by   = user ) ).
    ENDLOOP.

    LOOP AT create-goodsreceipt INTO DATA(receipt).
      UPDATE zerp_po_h SET status = 'C'
        WHERE po_id = @receipt-PurchaseOrder
          AND NOT EXISTS ( SELECT i~po_id FROM zerp_po_i AS i
                             WHERE i~po_id = @receipt-PurchaseOrder
                               AND i~received_qty < i~quantity ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
