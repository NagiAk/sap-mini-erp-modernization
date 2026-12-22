*&---------------------------------------------------------------------*
*& Report ZERP_LEG_DUNNING
*& Dunning run: remind customers about overdue invoices
*&---------------------------------------------------------------------*
REPORT zerp_leg_dunning.

TABLES: zerp_config, zerp_dunning.

DATA: it_inv TYPE zerp_inv_h OCCURS 0 WITH HEADER LINE.

DATA: BEGIN OF it_log OCCURS 0,
        invoice_id(10),
        level(1),
        days(6),
        msg(40),
      END OF it_log.

DATA: g_days_1   TYPE i,
      g_days_2   TYPE i,
      g_days_3   TYPE i,
      g_fee_2    TYPE p DECIMALS 2,
      g_fee_3    TYPE p DECIMALS 2,
      g_overdue  TYPE i,
      g_level(1) TYPE n,
      g_cnt      TYPE i.

START-OF-SELECTION.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'DUNNING_DAYS_1'.
  g_days_1 = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'DUNNING_DAYS_2'.
  g_days_2 = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'DUNNING_DAYS_3'.
  g_days_3 = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'DUNNING_FEE_2'.
  g_fee_2 = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'DUNNING_FEE_3'.
  g_fee_3 = zerp_config-config_value.

  SELECT * FROM zerp_inv_h INTO TABLE it_inv
    WHERE status = 'O'
    ORDER BY invoice_id.

  LOOP AT it_inv.
    g_overdue = sy-datum - it_inv-invoice_date.

    IF g_overdue > g_days_1.
      g_level = 1.
    ELSEIF g_overdue > g_days_2.
      g_level = 2.
    ELSEIF g_overdue > g_days_3.
      g_level = 3.
    ELSE.
      CONTINUE.
    ENDIF.

    IF g_level <= it_inv-dunning_level.
      CONTINUE.
    ENDIF.

    CLEAR zerp_dunning.
    zerp_dunning-invoice_id    = it_inv-invoice_id.
    zerp_dunning-dunning_level = g_level.
    zerp_dunning-dunning_date  = sy-datum.
    zerp_dunning-days_overdue  = g_overdue.
    zerp_dunning-currency      = it_inv-currency.
    IF g_level = 2.
      zerp_dunning-fee = g_fee_2.
    ELSEIF g_level = 3.
      zerp_dunning-fee = g_fee_3.
    ENDIF.
    INSERT zerp_dunning.

    UPDATE zerp_inv_h SET dunning_level = g_level
      WHERE invoice_id = it_inv-invoice_id.
    COMMIT WORK.

    g_cnt = g_cnt + 1.
    CLEAR it_log.
    it_log-invoice_id = it_inv-invoice_id.
    it_log-level      = g_level.
    it_log-days       = g_overdue.
    it_log-msg        = 'Reminder created'.
    APPEND it_log.
  ENDLOOP.

  WRITE: / 'Dunning run finished'.
  WRITE: / 'Reminders created:', g_cnt.
  ULINE.
  LOOP AT it_log.
    WRITE: / it_log-invoice_id, it_log-level, it_log-days, it_log-msg.
  ENDLOOP.
