CLASS zcl_erp_reorder_run DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_erp_reorder_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA products TYPE zcl_erp_reorder_calc=>tt_products.

    SELECT FROM zerp_product AS p
      LEFT OUTER JOIN zerp_stock AS s ON s~product_id = p~product_id
      FIELDS p~product_id, p~supplier_id, s~quantity AS stock, p~reorder_point, p~reorder_qty
      INTO CORRESPONDING FIELDS OF TABLE @products.

    SELECT FROM zr_erp_purchaseorderitem AS i
      INNER JOIN zr_erp_purchaseorder AS h ON h~PurchaseOrder = i~PurchaseOrder
      FIELDS i~Product, SUM( i~Quantity - i~ReceivedQuantity ) AS open_qty
      WHERE h~Status = 'O'
      GROUP BY i~Product
      INTO TABLE @DATA(open_orders).

    LOOP AT products REFERENCE INTO DATA(product).
      product->on_order = VALUE #( open_orders[ Product = product->product_id ]-open_qty OPTIONAL ).
    ENDLOOP.

    LOOP AT zcl_erp_reorder_calc=>proposals( products ) INTO DATA(first)
         GROUP BY first-supplier_id INTO DATA(supplier).

      MODIFY ENTITIES OF zr_erp_purchaseorder
        ENTITY PurchaseOrder
          CREATE FIELDS ( Supplier )
          WITH VALUE #( ( %cid = 'PO' Supplier = first-supplier_id ) )
          CREATE BY \_Items FIELDS ( Product Quantity )
          WITH VALUE #( ( %cid_ref = 'PO'
                          %target  = VALUE #( FOR p IN GROUP supplier INDEX INTO i
                                              ( %cid     = |ITEM{ i }|
                                                Product  = p-product_id
                                                Quantity = p-reorder_qty ) ) ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_purchaseorder
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        out->write( |{ first-supplier_id }: purchase order { mapped-purchaseorder[ 1 ]-PurchaseOrder } created| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-purchaseorder[ 1 ]-%msg OPTIONAL ).
      out->write( |{ first-supplier_id }: skipped{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
