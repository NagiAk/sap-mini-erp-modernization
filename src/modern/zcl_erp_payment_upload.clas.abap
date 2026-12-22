CLASS zcl_erp_payment_upload DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    METHODS to_amount
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE zerp_payment-amount.
ENDCLASS.


CLASS zcl_erp_payment_upload IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(file) = |bank_ref;invoice_id;payment_date;amount\n| &&
                 |BANK-0001;IV00000001;20261220;100.00\n| &&
                 |BANK-0001;IV00000001;20261220;100.00\n| &&
                 |BANK-0002;IV99999999;20261220;50.00\n| &&
                 |BANK-0003;IV00000002;20261221;999999.00\n| &&
                 |BANK-0004;IV00000002;20261221;abc|.

    DATA: bank_ref TYPE zerp_payment-bank_reference,
          invoice  TYPE zerp_payment-invoice_id,
          pay_date TYPE zerp_payment-payment_date,
          amount   TYPE string.

    SPLIT file AT |\n| INTO TABLE DATA(lines).
    DELETE lines INDEX 1.

    LOOP AT lines INTO DATA(line).
      SPLIT line AT ';' INTO bank_ref invoice pay_date amount.

      MODIFY ENTITIES OF zr_erp_payment
        ENTITY Payment CREATE FIELDS ( Invoice PaymentDate Amount BankReference )
        WITH VALUE #( ( %cid          = 'PAY'
                        Invoice       = invoice
                        PaymentDate   = pay_date
                        Amount        = to_amount( amount )
                        BankReference = bank_ref ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_payment
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        out->write( |{ bank_ref }: payment { mapped-payment[ 1 ]-Payment } posted to { invoice }| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      DATA(msg) = VALUE #( reported-payment[ 1 ]-%msg OPTIONAL ).
      out->write( |{ bank_ref }: rejected{ COND #( WHEN msg IS BOUND THEN `, ` && msg->if_message~get_text( ) ) }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD to_amount.
    TRY.
        result = text.
      CATCH cx_sy_conversion_error.
        result = 0.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
