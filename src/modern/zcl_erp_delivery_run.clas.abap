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
        COMMIT ENTITIES RESPONSE OF zr_erp_salesorder FAILED DATA(commit_failed).
        IF commit_failed IS INITIAL.
          out->write( |{ order-SalesOrder }: delivered| ).
          CONTINUE.
        ENDIF.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-salesorder[ 1 ]-%msg OPTIONAL ).
      out->write( |{ order-SalesOrder }: skipped{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
