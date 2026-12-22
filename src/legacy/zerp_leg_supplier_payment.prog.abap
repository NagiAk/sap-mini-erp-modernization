*&---------------------------------------------------------------------*
*& Report ZERP_LEG_SUPPLIER_PAYMENT
*& Daily payment run: pay supplier invoices that are due
*&---------------------------------------------------------------------*
REPORT zerp_leg_supplier_payment.

TABLES: zerp_supplier, zerp_spayment.

DATA: it_sinv TYPE zerp_sinv_h OCCURS 0 WITH HEADER LINE.

DATA: g_spay_id(10),
      g_disc     TYPE p DECIMALS 2,
      g_total    TYPE p DECIMALS 2,
      g_cnt      TYPE i.

START-OF-SELECTION.
  SELECT * FROM zerp_sinv_h INTO TABLE it_sinv
    WHERE status <> 'P'
      AND due_date = sy-datum
    ORDER BY sinv_id.

  LOOP AT it_sinv.
    SELECT SINGLE * FROM zerp_supplier
      WHERE supplier_id = it_sinv-supplier_id.

    g_disc = it_sinv-gross_amount * zerp_supplier-discount_pct / 100.

    PERFORM get_next_spay_id.
    CLEAR zerp_spayment.
    zerp_spayment-spay_id         = g_spay_id.
    zerp_spayment-sinv_id         = it_sinv-sinv_id.
    zerp_spayment-supplier_id     = it_sinv-supplier_id.
    zerp_spayment-payment_date    = sy-datum.
    zerp_spayment-amount          = it_sinv-gross_amount - g_disc.
    zerp_spayment-discount_amount = g_disc.
    zerp_spayment-currency        = it_sinv-currency.
    INSERT zerp_spayment.

    UPDATE zerp_sinv_h SET status = 'P'
      WHERE sinv_id = it_sinv-sinv_id.
    COMMIT WORK.

    g_cnt   = g_cnt + 1.
    g_total = g_total + zerp_spayment-amount.
    WRITE: / it_sinv-sinv_id, it_sinv-supplier_id, zerp_spayment-amount, g_disc.
  ENDLOOP.

  ULINE.
  WRITE: / 'Invoices paid:', g_cnt.
  WRITE: / 'Total paid:   ', g_total.

*&---------------------------------------------------------------------*
FORM get_next_spay_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( spay_id ) FROM zerp_spayment INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'SP' l_num INTO g_spay_id.
ENDFORM.
