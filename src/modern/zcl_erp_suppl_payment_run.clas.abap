CLASS zcl_erp_suppl_payment_run DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_erp_suppl_payment_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(today) = cl_abap_context_info=>get_system_date( ).

    SELECT FROM zr_erp_supplierinvoice AS i
      INNER JOIN zerp_supplier AS s ON s~supplier_id = i~Supplier
      FIELDS i~SupplierInvoice, i~InvoiceDate, i~DueDate, i~GrossAmount, s~discount_days, s~discount_pct
      WHERE i~Status = 'O'
      ORDER BY i~SupplierInvoice
      INTO TABLE @DATA(invoices).

    LOOP AT invoices INTO DATA(invoice).
      DATA(discount) = zcl_erp_receipt_calc=>cash_discount( gross         = invoice-GrossAmount
                                                            invoice_date  = invoice-InvoiceDate
                                                            pay_date      = today
                                                            discount_days = invoice-discount_days
                                                            discount_pct  = invoice-discount_pct ).
      IF invoice-DueDate > today AND discount IS INITIAL.
        CONTINUE.
      ENDIF.

      MODIFY ENTITIES OF zr_erp_supplierinvoice
        ENTITY SupplierInvoice EXECUTE pay FROM VALUE #( ( SupplierInvoice = invoice-SupplierInvoice ) )
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        COMMIT ENTITIES RESPONSE OF zr_erp_supplierinvoice FAILED DATA(commit_failed).
        IF commit_failed IS INITIAL.
          out->write( |{ invoice-SupplierInvoice }: paid { invoice-GrossAmount - discount }, discount { discount }| ).
          CONTINUE.
        ENDIF.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-supplierinvoice[ 1 ]-%msg OPTIONAL ).
      out->write( |{ invoice-SupplierInvoice }: skipped{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
