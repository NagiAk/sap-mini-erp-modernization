*&---------------------------------------------------------------------*
*& Report ZERP_LEG_PAYMENT
*& Post incoming payments from the bank statement file
*&---------------------------------------------------------------------*
REPORT zerp_leg_payment.

TABLES: zerp_inv_h, zerp_payment.

DATA: BEGIN OF it_file OCCURS 0,
        line(255),
      END OF it_file.

DATA: BEGIN OF it_rec OCCURS 0,
        bank_ref(35),
        invoice_id(10),
        pay_date(8),
        amount(20),
      END OF it_rec.

DATA: g_pay_id(10),
      g_amount   TYPE p DECIMALS 2,
      g_cnt      TYPE i.

PARAMETERS: p_file(128) TYPE c DEFAULT '/tmp/zerp_in/bank.csv' LOWER CASE.

START-OF-SELECTION.
  OPEN DATASET p_file FOR INPUT IN TEXT MODE ENCODING DEFAULT.
  DO.
    READ DATASET p_file INTO it_file-line.
    IF sy-subrc <> 0.
      EXIT.
    ENDIF.
    APPEND it_file.
  ENDDO.
  CLOSE DATASET p_file.

  LOOP AT it_file.
    IF sy-tabix = 1.
      CONTINUE.
    ENDIF.
    CLEAR it_rec.
    SPLIT it_file-line AT ';' INTO it_rec-bank_ref it_rec-invoice_id
          it_rec-pay_date it_rec-amount.
    APPEND it_rec.
  ENDLOOP.

  LOOP AT it_rec.
    SELECT SINGLE * FROM zerp_inv_h
      WHERE invoice_id = it_rec-invoice_id.

    g_amount = it_rec-amount.

    PERFORM get_next_payment_id.
    CLEAR zerp_payment.
    zerp_payment-payment_id     = g_pay_id.
    zerp_payment-invoice_id     = it_rec-invoice_id.
    zerp_payment-customer_id    = zerp_inv_h-customer_id.
    zerp_payment-payment_date   = it_rec-pay_date.
    zerp_payment-amount         = g_amount.
    zerp_payment-currency       = zerp_inv_h-currency.
    zerp_payment-bank_reference = it_rec-bank_ref.
    INSERT zerp_payment.

    zerp_inv_h-paid_amount = zerp_inv_h-paid_amount + g_amount.
    IF g_amount = zerp_inv_h-gross_amount.
      zerp_inv_h-status = 'P'.
    ENDIF.
    UPDATE zerp_inv_h.
    COMMIT WORK.

    g_cnt = g_cnt + 1.
    WRITE: / it_rec-bank_ref, zerp_inv_h-invoice_id, g_amount, zerp_inv_h-status.
  ENDLOOP.

  ULINE.
  WRITE: / 'Payments posted:', g_cnt.

*&---------------------------------------------------------------------*
FORM get_next_payment_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( payment_id ) FROM zerp_payment INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'PY' l_num INTO g_pay_id.
ENDFORM.
