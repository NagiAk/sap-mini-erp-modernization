CLASS zcl_erp_suppl_invoice_upload DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_row,
             supplier_ref TYPE zerp_sinv_h-supplier_ref,
             po_id        TYPE zerp_sinv_h-po_id,
             po_item      TYPE string,
             quantity     TYPE string,
             price        TYPE string,
             invoice_date TYPE zerp_sinv_h-invoice_date,
           END OF ty_row,
           tt_rows TYPE SORTED TABLE OF ty_row WITH NON-UNIQUE KEY supplier_ref po_id.

    METHODS to_number
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE decfloat34.
ENDCLASS.


CLASS zcl_erp_suppl_invoice_upload IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(file) = |supplier_ref;po_id;po_item;quantity;price;invoice_date\n| &&
                 |INV-1001;PO00000001;10;5;120.00;20261222\n| &&
                 |INV-1002;PO00000002;10;5;250.00;20261222\n| &&
                 |INV-1003;PO99999999;10;1;10.00;20261222|.

    SPLIT file AT |\n| INTO TABLE DATA(lines).
    DELETE lines INDEX 1.

    DATA rows TYPE tt_rows.
    LOOP AT lines INTO DATA(line).
      DATA(row) = VALUE ty_row( ).
      SPLIT line AT ';' INTO row-supplier_ref row-po_id row-po_item row-quantity row-price row-invoice_date.
      INSERT row INTO TABLE rows.
    ENDLOOP.

    LOOP AT rows INTO DATA(first) GROUP BY ( ref = first-supplier_ref po = first-po_id ) INTO DATA(invoice).
      MODIFY ENTITIES OF zr_erp_supplierinvoice
        ENTITY SupplierInvoice
          CREATE FIELDS ( PurchaseOrder SupplierReference InvoiceDate )
          WITH VALUE #( ( %cid              = 'SI'
                          PurchaseOrder     = first-po_id
                          SupplierReference = first-supplier_ref
                          InvoiceDate       = first-invoice_date ) )
          CREATE BY \_Items FIELDS ( PurchaseOrderItem Quantity UnitPrice )
          WITH VALUE #( ( %cid_ref = 'SI'
                          %target  = VALUE #( FOR r IN GROUP invoice INDEX INTO i
                                              ( %cid              = |ITEM{ i }|
                                                PurchaseOrderItem = CONV #( r-po_item )
                                                Quantity          = to_number( r-quantity )
                                                UnitPrice         = to_number( r-price ) ) ) ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_supplierinvoice
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        SELECT SINGLE FROM zr_erp_supplierinvoice FIELDS Status, BlockReason
          WHERE SupplierInvoice = @mapped-supplierinvoice[ 1 ]-SupplierInvoice
          INTO @DATA(saved).
        out->write( |{ first-supplier_ref }: { mapped-supplierinvoice[ 1 ]-SupplierInvoice } posted, |
                 && |{ COND #( WHEN saved-Status = 'B' THEN `blocked: ` && saved-BlockReason ELSE `ready to pay` ) }| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-supplierinvoice[ 1 ]-%msg OPTIONAL ).
      out->write( |{ first-supplier_ref }: rejected{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD to_number.
    TRY.
        result = text.
      CATCH cx_sy_conversion_error.
        result = 0.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
