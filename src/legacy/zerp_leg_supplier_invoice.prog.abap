*&---------------------------------------------------------------------*
*& Report ZERP_LEG_SUPPLIER_INVOICE
*& Post supplier invoices from the scanning file, three-way match
*&---------------------------------------------------------------------*
REPORT zerp_leg_supplier_invoice.

TABLES: zerp_po_h, zerp_po_i, zerp_supplier, zerp_config, zerp_sinv_h, zerp_sinv_i.

DATA: BEGIN OF it_file OCCURS 0,
        line(255),
      END OF it_file.

DATA: BEGIN OF it_rec OCCURS 0,
        supplier_ref(20),
        po_id(10),
        po_item(6),
        quantity(20),
        price(20),
        inv_date(8),
      END OF it_rec.

DATA: wa_rec LIKE it_rec.

DATA: g_sinv_id(10),
      g_item_no(6) TYPE n,
      g_qty        TYPE p DECIMALS 3,
      g_price      TYPE p DECIMALS 2,
      g_tol        TYPE p DECIMALS 2,
      g_tax_rate   TYPE p DECIMALS 2,
      g_net        TYPE p DECIMALS 2,
      g_cnt        TYPE i.

PARAMETERS: p_file(128) TYPE c DEFAULT '/tmp/zerp_in/supplier_invoices.csv' LOWER CASE.

START-OF-SELECTION.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'MATCH_PRICE_TOL'.
  g_tol = zerp_config-config_value.
  SELECT SINGLE * FROM zerp_config WHERE config_key = 'TAX_RATE'.
  g_tax_rate = zerp_config-config_value.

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
    SPLIT it_file-line AT ';' INTO it_rec-supplier_ref it_rec-po_id it_rec-po_item
          it_rec-quantity it_rec-price it_rec-inv_date.
    APPEND it_rec.
  ENDLOOP.
  SORT it_rec BY supplier_ref.

  LOOP AT it_rec.
    wa_rec = it_rec.
    AT NEW supplier_ref.
      SELECT SINGLE * FROM zerp_po_h WHERE po_id = wa_rec-po_id.
      SELECT SINGLE * FROM zerp_supplier WHERE supplier_id = zerp_po_h-supplier_id.
      PERFORM get_next_sinv_id.
      CLEAR: zerp_sinv_h, g_net.
      zerp_sinv_h-sinv_id      = g_sinv_id.
      zerp_sinv_h-supplier_id  = zerp_po_h-supplier_id.
      zerp_sinv_h-po_id        = wa_rec-po_id.
      zerp_sinv_h-supplier_ref = wa_rec-supplier_ref.
      zerp_sinv_h-invoice_date = wa_rec-inv_date.
      zerp_sinv_h-due_date     = zerp_sinv_h-invoice_date + zerp_supplier-payment_days.
      zerp_sinv_h-currency     = zerp_po_h-currency.
      zerp_sinv_h-status       = 'O'.
      g_item_no = 0.
    ENDAT.

    SELECT SINGLE * FROM zerp_po_i
      WHERE po_id   = it_rec-po_id
        AND item_no = it_rec-po_item.

    g_qty   = it_rec-quantity.
    g_price = it_rec-price.

    IF g_qty > zerp_po_i-quantity.
      zerp_sinv_h-status       = 'B'.
      zerp_sinv_h-block_reason = 'Quantity above order'.
    ENDIF.
    IF g_price - zerp_po_i-unit_price > g_tol.
      zerp_sinv_h-status       = 'B'.
      zerp_sinv_h-block_reason = 'Price above order'.
    ENDIF.

    g_item_no = g_item_no + 10.
    CLEAR zerp_sinv_i.
    zerp_sinv_i-sinv_id    = g_sinv_id.
    zerp_sinv_i-item_no    = g_item_no.
    zerp_sinv_i-po_item    = it_rec-po_item.
    zerp_sinv_i-product_id = zerp_po_i-product_id.
    zerp_sinv_i-unit       = zerp_po_i-unit.
    zerp_sinv_i-quantity   = g_qty.
    zerp_sinv_i-unit_price = g_price.
    zerp_sinv_i-net_amount = g_qty * g_price.
    zerp_sinv_i-currency   = zerp_po_h-currency.
    INSERT zerp_sinv_i.
    g_net = g_net + zerp_sinv_i-net_amount.

    AT END OF supplier_ref.
      zerp_sinv_h-net_amount   = g_net.
      zerp_sinv_h-tax_amount   = g_net * g_tax_rate / 100.
      zerp_sinv_h-gross_amount = zerp_sinv_h-net_amount + zerp_sinv_h-tax_amount.
      INSERT zerp_sinv_h.
      COMMIT WORK.
      g_cnt = g_cnt + 1.
      WRITE: / zerp_sinv_h-supplier_ref, zerp_sinv_h-sinv_id, zerp_sinv_h-status, zerp_sinv_h-block_reason.
    ENDAT.
  ENDLOOP.

  ULINE.
  WRITE: / 'Supplier invoices posted:', g_cnt.

*&---------------------------------------------------------------------*
FORM get_next_sinv_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( sinv_id ) FROM zerp_sinv_h INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'SI' l_num INTO g_sinv_id.
ENDFORM.
