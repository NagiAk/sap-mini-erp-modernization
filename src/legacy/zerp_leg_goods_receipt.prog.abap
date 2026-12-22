*&---------------------------------------------------------------------*
*& Report ZERP_LEG_GOODS_RECEIPT
*& Post goods receipts from the warehouse scanner file
*&---------------------------------------------------------------------*
REPORT zerp_leg_goods_receipt.

TABLES: zerp_po_h, zerp_po_i, zerp_gr_h, zerp_gr_i, zerp_stock, zerp_stock_move.

DATA: BEGIN OF it_file OCCURS 0,
        line(255),
      END OF it_file.

DATA: BEGIN OF it_rec OCCURS 0,
        po_id(10),
        po_item(6),
        quantity(20),
      END OF it_rec.

DATA: g_gr_id(10),
      g_move_id(10),
      g_item_no(6) TYPE n,
      g_qty        TYPE p DECIMALS 3,
      g_cnt        TYPE i.

PARAMETERS: p_file(128) TYPE c DEFAULT '/tmp/zerp_in/receipts.csv' LOWER CASE.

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
    SPLIT it_file-line AT ';' INTO it_rec-po_id it_rec-po_item it_rec-quantity.
    APPEND it_rec.
  ENDLOOP.
  SORT it_rec BY po_id.

  LOOP AT it_rec.
    AT NEW po_id.
      SELECT SINGLE * FROM zerp_po_h WHERE po_id = it_rec-po_id.
      PERFORM get_next_gr_id.
      CLEAR zerp_gr_h.
      zerp_gr_h-gr_id       = g_gr_id.
      zerp_gr_h-po_id       = it_rec-po_id.
      zerp_gr_h-supplier_id = zerp_po_h-supplier_id.
      zerp_gr_h-gr_date     = sy-datum.
      zerp_gr_h-created_by  = sy-uname.
      INSERT zerp_gr_h.
      g_item_no = 0.
      g_cnt = g_cnt + 1.
    ENDAT.

    SELECT SINGLE * FROM zerp_po_i
      WHERE po_id   = it_rec-po_id
        AND item_no = it_rec-po_item.

    g_qty = it_rec-quantity.

    g_item_no = g_item_no + 10.
    CLEAR zerp_gr_i.
    zerp_gr_i-gr_id      = g_gr_id.
    zerp_gr_i-item_no    = g_item_no.
    zerp_gr_i-po_item    = it_rec-po_item.
    zerp_gr_i-product_id = zerp_po_i-product_id.
    zerp_gr_i-unit       = zerp_po_i-unit.
    zerp_gr_i-quantity   = g_qty.
    INSERT zerp_gr_i.

    zerp_po_i-received_qty = zerp_po_i-received_qty + g_qty.
    UPDATE zerp_po_i.

    SELECT SINGLE * FROM zerp_stock
      WHERE product_id = zerp_po_i-product_id.
    zerp_stock-quantity     = zerp_stock-quantity + g_qty.
    zerp_stock-last_changed = sy-datum.
    UPDATE zerp_stock.

    PERFORM get_next_move_id.
    CLEAR zerp_stock_move.
    zerp_stock_move-move_id      = g_move_id.
    zerp_stock_move-product_id   = zerp_po_i-product_id.
    zerp_stock_move-move_type    = '101'.
    zerp_stock_move-unit         = zerp_po_i-unit.
    zerp_stock_move-quantity     = g_qty.
    zerp_stock_move-move_date    = sy-datum.
    zerp_stock_move-ref_doc_type = 'GR'.
    zerp_stock_move-ref_doc_id   = g_gr_id.
    zerp_stock_move-created_by   = sy-uname.
    INSERT zerp_stock_move.

    UPDATE zerp_po_h SET status = 'C'
      WHERE po_id = it_rec-po_id.
    COMMIT WORK.
  ENDLOOP.

  WRITE: / 'Goods receipts posted:', g_cnt.

*&---------------------------------------------------------------------*
FORM get_next_gr_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( gr_id ) FROM zerp_gr_h INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'GR' l_num INTO g_gr_id.
ENDFORM.

*&---------------------------------------------------------------------*
FORM get_next_move_id.
  DATA: l_max(10),
        l_num(8) TYPE n.

  SELECT MAX( move_id ) FROM zerp_stock_move INTO l_max.
  l_num = l_max+2(8).
  l_num = l_num + 1.
  CONCATENATE 'SM' l_num INTO g_move_id.
ENDFORM.
