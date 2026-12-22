*&---------------------------------------------------------------------*
*& Report ZERP_LEG_REORDER
*& Nightly reorder run: requisitions and purchase orders for low stock
*&---------------------------------------------------------------------*
REPORT zerp_leg_reorder.

TABLES: zerp_product, zerp_preq, zerp_po_h, zerp_po_i.

DATA: BEGIN OF it_low OCCURS 0,
        product_id   LIKE zerp_product-product_id,
        supplier_id  LIKE zerp_product-supplier_id,
        base_unit    LIKE zerp_product-base_unit,
        reorder_qty  LIKE zerp_product-reorder_qty,
        price        LIKE zerp_product-purchase_price,
        preq_id(10),
      END OF it_low.

DATA: it_stock TYPE zerp_stock OCCURS 0 WITH HEADER LINE.

DATA: g_preq_id(10),
      g_po_id(10),
      g_item_no(6) TYPE n,
      g_cnt_preq   TYPE i,
      g_cnt_po     TYPE i.

START-OF-SELECTION.
  SELECT * FROM zerp_stock INTO TABLE it_stock.

  LOOP AT it_stock.
    SELECT SINGLE * FROM zerp_product
      WHERE product_id = it_stock-product_id.
    IF it_stock-quantity < zerp_product-reorder_point.
      CLEAR it_low.
      it_low-product_id  = zerp_product-product_id.
      it_low-supplier_id = zerp_product-supplier_id.
      it_low-base_unit   = zerp_product-base_unit.
      it_low-reorder_qty = zerp_product-reorder_qty.
      it_low-price       = zerp_product-purchase_price.
      APPEND it_low.
    ENDIF.
  ENDLOOP.

  LOOP AT it_low.
    PERFORM get_next_preq_id.
    CLEAR zerp_preq.
    zerp_preq-preq_id      = g_preq_id.
    zerp_preq-product_id   = it_low-product_id.
    zerp_preq-supplier_id  = it_low-supplier_id.
    zerp_preq-unit         = it_low-base_unit.
    zerp_preq-quantity     = it_low-reorder_qty.
    zerp_preq-request_date = sy-datum.
    zerp_preq-status       = 'N'.
    INSERT zerp_preq.
    it_low-preq_id = g_preq_id.
    MODIFY it_low.
    g_cnt_preq = g_cnt_preq + 1.
  ENDLOOP.

  LOOP AT it_low.
    AT NEW supplier_id.
      PERFORM get_next_po_id.
      CLEAR zerp_po_h.
      zerp_po_h-po_id       = g_po_id.
      zerp_po_h-supplier_id = it_low-supplier_id.
      zerp_po_h-po_date     = sy-datum.
      zerp_po_h-status      = 'O'.
      zerp_po_h-currency    = 'EUR'.
      zerp_po_h-created_by  = sy-uname.
      INSERT zerp_po_h.
      g_item_no = 0.
      g_cnt_po = g_cnt_po + 1.
    ENDAT.

    g_item_no = g_item_no + 10.
    CLEAR zerp_po_i.
    zerp_po_i-po_id      = g_po_id.
    zerp_po_i-item_no    = g_item_no.
    zerp_po_i-preq_id    = it_low-preq_id.
    zerp_po_i-product_id = it_low-product_id.
    zerp_po_i-unit       = it_low-base_unit.
    zerp_po_i-quantity   = it_low-reorder_qty.
    zerp_po_i-unit_price = it_low-price.
    zerp_po_i-currency   = 'EUR'.
    INSERT zerp_po_i.

    UPDATE zerp_preq SET status = 'O' po_id = g_po_id
      WHERE preq_id = it_low-preq_id.
  ENDLOOP.
  COMMIT WORK.

  WRITE: / 'Reorder run finished'.
  WRITE: / 'Requisitions:', g_cnt_preq.
  WRITE: / 'Purchase orders:', g_cnt_po.

*&---------------------------------------------------------------------*
FORM get_next_preq_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( preq_id ) FROM zerp_preq INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'PR' l_num INTO g_preq_id.
ENDFORM.

*&---------------------------------------------------------------------*
FORM get_next_po_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( po_id ) FROM zerp_po_h INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'PO' l_num INTO g_po_id.
ENDFORM.
