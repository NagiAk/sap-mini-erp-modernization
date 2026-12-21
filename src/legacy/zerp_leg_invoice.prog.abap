*&---------------------------------------------------------------------*
*& Report ZERP_LEG_INVOICE
*& Invoice run: bill all open deliveries
*&---------------------------------------------------------------------*
REPORT zerp_leg_invoice.

TABLES: zerp_customer, zerp_product, zerp_config, zerp_inv_h, zerp_inv_i.

DATA: it_dlv   TYPE zerp_dlv_h OCCURS 0 WITH HEADER LINE,
      it_items TYPE zerp_dlv_i OCCURS 0 WITH HEADER LINE.

DATA: BEGIN OF it_log OCCURS 0,
        delivery_id(10),
        invoice_id(10),
        gross(16),
      END OF it_log.

DATA: g_inv_id(10),
      g_item_no(6)  TYPE n,
      g_key(30),
      g_tax_rate    TYPE p DECIMALS 2,
      g_qty_limit   TYPE p DECIMALS 3,
      g_qty_pct     TYPE p DECIMALS 2,
      g_disc        TYPE p DECIMALS 2,
      g_net         TYPE p DECIMALS 2,
      g_tax         TYPE p DECIMALS 2,
      g_item_tax    TYPE p DECIMALS 2,
      g_cnt         TYPE i.

START-OF-SELECTION.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'TAX_RATE'.
  g_tax_rate = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'QTY_DISC_LIMIT'.
  g_qty_limit = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'QTY_DISC_PCT'.
  g_qty_pct = zerp_config-config_value.

  SELECT * FROM zerp_dlv_h INTO TABLE it_dlv
    WHERE status = 'O'
    ORDER BY delivery_id.

  LOOP AT it_dlv.
    REFRESH it_items.
    SELECT * FROM zerp_dlv_i INTO TABLE it_items
      WHERE delivery_id = it_dlv-delivery_id
      ORDER BY item_no.

    SELECT SINGLE * FROM zerp_customer
      WHERE customer_id = it_dlv-customer_id.

    CONCATENATE 'DISCOUNT_' zerp_customer-discount_class INTO g_key.
    SELECT SINGLE * FROM zerp_config WHERE config_key = g_key.
    g_disc = zerp_config-config_value.

    PERFORM create_invoice.

    UPDATE zerp_dlv_h SET status = 'I'
      WHERE delivery_id = it_dlv-delivery_id.
    COMMIT WORK.
  ENDLOOP.

  PERFORM write_log.

*&---------------------------------------------------------------------*
FORM create_invoice.
  PERFORM get_next_invoice_id.

  CLEAR: g_net, g_tax.
  g_item_no = 0.
  LOOP AT it_items.
    SELECT SINGLE * FROM zerp_product
      WHERE product_id = it_items-product_id.

    g_item_no = g_item_no + 10.
    CLEAR zerp_inv_i.
    zerp_inv_i-invoice_id   = g_inv_id.
    zerp_inv_i-item_no      = g_item_no.
    zerp_inv_i-product_id   = it_items-product_id.
    zerp_inv_i-unit         = it_items-unit.
    zerp_inv_i-quantity     = it_items-quantity.
    zerp_inv_i-unit_price   = zerp_product-sales_price.
    zerp_inv_i-currency     = zerp_product-currency.
    zerp_inv_i-discount_pct = g_disc.
    IF it_items-quantity > g_qty_limit.
      zerp_inv_i-discount_pct = zerp_inv_i-discount_pct + g_qty_pct.
    ENDIF.
    zerp_inv_i-net_amount = zerp_inv_i-quantity * zerp_inv_i-unit_price
                          * ( 100 - zerp_inv_i-discount_pct ) / 100.
    INSERT zerp_inv_i.

    g_net      = g_net + zerp_inv_i-net_amount.
    g_item_tax = zerp_inv_i-net_amount * g_tax_rate / 100.
    g_tax      = g_tax + g_item_tax.
  ENDLOOP.

  CLEAR zerp_inv_h.
  zerp_inv_h-invoice_id   = g_inv_id.
  zerp_inv_h-delivery_id  = it_dlv-delivery_id.
  zerp_inv_h-order_id     = it_dlv-order_id.
  zerp_inv_h-customer_id  = it_dlv-customer_id.
  zerp_inv_h-invoice_date = sy-datum.
  zerp_inv_h-due_date     = sy-datum + zerp_customer-payment_days.
  zerp_inv_h-net_amount   = g_net.
  zerp_inv_h-tax_amount   = g_tax.
  zerp_inv_h-gross_amount = g_net + g_tax.
  zerp_inv_h-currency     = zerp_customer-currency.
  zerp_inv_h-status       = 'O'.
  INSERT zerp_inv_h.

  g_cnt = g_cnt + 1.
  CLEAR it_log.
  it_log-delivery_id = it_dlv-delivery_id.
  it_log-invoice_id  = g_inv_id.
  WRITE zerp_inv_h-gross_amount TO it_log-gross CURRENCY zerp_inv_h-currency.
  APPEND it_log.
ENDFORM.

*&---------------------------------------------------------------------*
FORM get_next_invoice_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( invoice_id ) FROM zerp_inv_h INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'IV' l_num INTO g_inv_id.
ENDFORM.

*&---------------------------------------------------------------------*
FORM write_log.
  WRITE: / 'Invoice run finished'.
  WRITE: / 'Invoices created:', g_cnt.
  ULINE.
  LOOP AT it_log.
    WRITE: / it_log-delivery_id, it_log-invoice_id, it_log-gross.
  ENDLOOP.
ENDFORM.
