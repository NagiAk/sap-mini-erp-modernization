CLASS zcl_erp_delivery_run DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_erp_delivery_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    SELECT SalesOrder FROM zr_erp_salesorder
      WHERE Status = 'N'
      ORDER BY SalesOrder
      INTO TABLE @DATA(orders).

    LOOP AT orders INTO DATA(order).
      MODIFY ENTITIES OF zr_erp_salesorder
        ENTITY SalesOrder EXECUTE deliver FROM VALUE #( ( SalesOrder = order-SalesOrder ) )
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        COMMIT ENTITIES.
        out->write( |{ order-SalesOrder }: delivered| ).
      ELSE.
        ROLLBACK ENTITIES.
        out->write( |{ order-SalesOrder }: skipped, { reported-salesorder[ 1 ]-%msg->if_message~get_text( ) }| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
