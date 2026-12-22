CLASS zcl_erp_goods_receipt_upload DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_row,
             po_id    TYPE zerp_po_h-po_id,
             po_item  TYPE zerp_po_i-item_no,
             quantity TYPE string,
           END OF ty_row,
           tt_rows TYPE SORTED TABLE OF ty_row WITH NON-UNIQUE KEY po_id.

    METHODS to_quantity
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE zerp_gr_i-quantity.
ENDCLASS.


CLASS zcl_erp_goods_receipt_upload IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(file) = |po_id;po_item;quantity\n| &&
                 |PO00000001;10;5\n| &&
                 |PO00000002;10;999\n| &&
                 |PO00000003;10;abc\n| &&
                 |PO99999999;10;1|.

    SPLIT file AT |\n| INTO TABLE DATA(lines).
    DELETE lines INDEX 1.

    DATA rows TYPE tt_rows.
    LOOP AT lines INTO DATA(line).
      DATA(row) = VALUE ty_row( ).
      SPLIT line AT ';' INTO row-po_id row-po_item row-quantity.
      INSERT row INTO TABLE rows.
    ENDLOOP.

    LOOP AT rows INTO DATA(first) GROUP BY first-po_id INTO DATA(order).
      MODIFY ENTITIES OF zr_erp_goodsreceipt
        ENTITY GoodsReceipt
          CREATE FIELDS ( PurchaseOrder )
          WITH VALUE #( ( %cid = 'GR' PurchaseOrder = first-po_id ) )
          CREATE BY \_Items FIELDS ( PurchaseOrderItem Quantity )
          WITH VALUE #( ( %cid_ref = 'GR'
                          %target  = VALUE #( FOR r IN GROUP order INDEX INTO i
                                              ( %cid              = |ITEM{ i }|
                                                PurchaseOrderItem = r-po_item
                                                Quantity          = to_quantity( r-quantity ) ) ) ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_goodsreceipt
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        out->write( |{ first-po_id }: goods receipt { mapped-goodsreceipt[ 1 ]-GoodsReceipt } posted| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-goodsreceipt[ 1 ]-%msg OPTIONAL ).
      out->write( |{ first-po_id }: rejected{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD to_quantity.
    TRY.
        result = text.
      CATCH cx_sy_conversion_error.
        result = 0.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
