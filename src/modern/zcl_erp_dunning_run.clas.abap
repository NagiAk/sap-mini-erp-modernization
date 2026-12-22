CLASS zcl_erp_dunning_run DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_erp_dunning_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(today) = cl_abap_context_info=>get_system_date( ).
    SELECT Invoice FROM zr_erp_invoice
      WHERE Status = 'O'
        AND DueDate < @today
      ORDER BY Invoice
      INTO TABLE @DATA(invoices).

    LOOP AT invoices INTO DATA(invoice).
      MODIFY ENTITIES OF zr_erp_invoice
        ENTITY Invoice EXECUTE dun FROM VALUE #( ( Invoice = invoice-Invoice ) )
        RESULT DATA(result) FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        COMMIT ENTITIES RESPONSE OF zr_erp_invoice FAILED DATA(commit_failed).
        IF commit_failed IS INITIAL.
          out->write( |{ invoice-Invoice }: reminder level { result[ 1 ]-%param-DunningLevel }| ).
          CONTINUE.
        ENDIF.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-invoice[ 1 ]-%msg OPTIONAL ).
      out->write( |{ invoice-Invoice }: skipped{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
