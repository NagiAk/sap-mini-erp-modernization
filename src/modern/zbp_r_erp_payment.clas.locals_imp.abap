CLASS lhc_payment DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Payment RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE Payment.

    METHODS setfrominvoice FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Payment~setFromInvoice.

    METHODS validatepayment FOR VALIDATE ON SAVE
      IMPORTING keys FOR Payment~validatePayment.
ENDCLASS.


CLASS lhc_payment IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_payment FIELDS MAX( payment_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid    = entity-%cid
                      Payment = |PY{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-payment.
    ENDLOOP.
  ENDMETHOD.


  METHOD setfrominvoice.
    READ ENTITIES OF zr_erp_payment IN LOCAL MODE
      ENTITY Payment FIELDS ( Invoice ) WITH CORRESPONDING #( keys )
      RESULT DATA(payments).

    SELECT invoice_id, customer_id, currency FROM zerp_inv_h
      FOR ALL ENTRIES IN @payments
      WHERE invoice_id = @payments-Invoice
      INTO TABLE @DATA(invoices).

    MODIFY ENTITIES OF zr_erp_payment IN LOCAL MODE
      ENTITY Payment UPDATE FIELDS ( Customer Currency )
      WITH VALUE #( FOR p IN payments
                    LET i = VALUE #( invoices[ invoice_id = p-Invoice ] OPTIONAL ) IN
                    ( %tky = p-%tky Customer = i-customer_id Currency = i-currency ) ).
  ENDMETHOD.


  METHOD validatepayment.
    READ ENTITIES OF zr_erp_payment IN LOCAL MODE
      ENTITY Payment FIELDS ( Invoice Amount BankReference ) WITH CORRESPONDING #( keys )
      RESULT DATA(payments).

    SELECT invoice_id, status, gross_amount, paid_amount FROM zerp_inv_h
      FOR ALL ENTRIES IN @payments
      WHERE invoice_id = @payments-Invoice
      INTO TABLE @DATA(invoices).

    SELECT bank_reference FROM zerp_payment
      FOR ALL ENTRIES IN @payments
      WHERE bank_reference = @payments-BankReference
      INTO TABLE @DATA(posted).

    LOOP AT payments INTO DATA(payment).
      DATA(invoice) = VALUE #( invoices[ invoice_id = payment-Invoice ] OPTIONAL ).
      DATA(error) = zcl_erp_invoice_calc=>payment_error(
        amount         = payment-Amount
        invoice_status = invoice-status
        open_amount    = invoice-gross_amount - invoice-paid_amount
        duplicate      = xsdbool( line_exists( posted[ bank_reference = payment-BankReference ] ) ) ).
      IF error IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = payment-%tky ) TO failed-payment.
      APPEND VALUE #( %tky = payment-%tky %msg = new_message_with_text( text = error ) ) TO reported-payment.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


CLASS lsc_zr_erp_payment DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_zr_erp_payment IMPLEMENTATION.

  METHOD save_modified.
    LOOP AT create-payment INTO DATA(payment).
      UPDATE zerp_inv_h SET paid_amount = paid_amount + @payment-Amount
        WHERE invoice_id = @payment-Invoice.
      UPDATE zerp_inv_h SET status = 'P'
        WHERE invoice_id = @payment-Invoice
          AND paid_amount >= gross_amount.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
