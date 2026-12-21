CLASS zcl_erp_invoice_run DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_erp_invoice_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    SELECT delivery_id FROM zerp_dlv_h
      WHERE status = 'O'
      ORDER BY delivery_id
      INTO TABLE @DATA(deliveries).

    LOOP AT deliveries INTO DATA(delivery).
      MODIFY ENTITIES OF zr_erp_invoice
        ENTITY Invoice CREATE FIELDS ( Delivery )
        WITH VALUE #( ( %cid = 'INV' Delivery = delivery-delivery_id ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_invoice
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        out->write( |{ delivery-delivery_id }: invoice { mapped-invoice[ 1 ]-Invoice } created| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-invoice[ 1 ]-%msg OPTIONAL ).
      out->write( |{ delivery-delivery_id }: skipped{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
