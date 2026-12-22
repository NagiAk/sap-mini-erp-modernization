CLASS lhc_supplierinvoice DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR SupplierInvoice RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE SupplierInvoice.

    METHODS earlynumbering_cba_items FOR NUMBERING
      IMPORTING entities FOR CREATE SupplierInvoice\_Items.

    METHODS match FOR DETERMINE ON SAVE
      IMPORTING keys FOR SupplierInvoice~match.

    METHODS validateinvoice FOR VALIDATE ON SAVE
      IMPORTING keys FOR SupplierInvoice~validateInvoice.

    METHODS pay FOR MODIFY
      IMPORTING keys FOR ACTION SupplierInvoice~pay RESULT result.

    METHODS release FOR MODIFY
      IMPORTING keys FOR ACTION SupplierInvoice~release RESULT result.

    METHODS config
      IMPORTING key           TYPE zerp_config-config_key
      RETURNING VALUE(result) TYPE zerp_inv_i-discount_pct.
ENDCLASS.


CLASS lhc_supplierinvoice IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create         = if_abap_behv=>auth-allowed
                      %action-pay     = if_abap_behv=>auth-allowed
                      %action-release = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_sinv_h FIELDS MAX( sinv_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid            = entity-%cid
                      SupplierInvoice = |SI{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-supplierinvoice.
    ENDLOOP.
  ENDMETHOD.


  METHOD earlynumbering_cba_items.
    LOOP AT entities INTO DATA(entity).
      LOOP AT entity-%target INTO DATA(target).
        APPEND VALUE #( %cid                = target-%cid
                        SupplierInvoice     = entity-SupplierInvoice
                        SupplierInvoiceItem = sy-tabix * 10 ) TO mapped-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD match.
    READ ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
      ENTITY SupplierInvoice FIELDS ( PurchaseOrder InvoiceDate ) WITH CORRESPONDING #( keys )
      RESULT DATA(invoices)
      ENTITY SupplierInvoice BY \_Items FIELDS ( PurchaseOrderItem Quantity UnitPrice ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    DATA(tolerance) = config( 'MATCH_PRICE_TOL' ).
    DATA(tax_rate) = config( 'TAX_RATE' ).

    LOOP AT invoices INTO DATA(invoice).
      SELECT SINGLE FROM zerp_po_h AS h
        INNER JOIN zerp_supplier AS s ON s~supplier_id = h~supplier_id
        FIELDS h~supplier_id, h~currency, s~payment_days
        WHERE h~po_id = @invoice-PurchaseOrder
        INTO @DATA(order).

      SELECT FROM zerp_po_i
        FIELDS item_no, product_id, unit, received_qty, unit_price
        WHERE po_id = @invoice-PurchaseOrder
        INTO TABLE @DATA(order_items).

      SELECT FROM zerp_sinv_i AS i
        INNER JOIN zerp_sinv_h AS h ON h~sinv_id = i~sinv_id
        FIELDS i~po_item, SUM( i~quantity ) AS invoiced
        WHERE h~po_id = @invoice-PurchaseOrder
        GROUP BY i~po_item
        INTO TABLE @DATA(already_invoiced).

      DATA(invoiced) = VALUE zcl_erp_receipt_calc=>tt_match(
        FOR i IN items WHERE ( SupplierInvoice = invoice-SupplierInvoice )
        ( po_item = i-PurchaseOrderItem quantity = i-Quantity price = i-UnitPrice ) ).
      DATA(expected) = VALUE zcl_erp_receipt_calc=>tt_match(
        FOR o IN order_items
        LET done = VALUE zerp_po_i-quantity( already_invoiced[ po_item = o-item_no ]-invoiced OPTIONAL ) IN
        ( po_item = o-item_no quantity = o-received_qty - done price = o-unit_price ) ).

      DATA(block) = zcl_erp_receipt_calc=>block_reason( invoiced      = invoiced
                                                        expected      = expected
                                                        tolerance_pct = tolerance ).
      DATA(net) = REDUCE zerp_sinv_h-net_amount( INIT n = 0 FOR l IN invoiced NEXT n = n + l-quantity * l-price ).
      DATA(tax) = CONV zerp_sinv_h-tax_amount( net * tax_rate / 100 ).

      MODIFY ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
        ENTITY SupplierInvoice
          UPDATE FIELDS ( Supplier DueDate NetAmount TaxAmount GrossAmount Currency Status BlockReason )
          WITH VALUE #( ( %tky        = invoice-%tky
                          Supplier    = order-supplier_id
                          DueDate     = invoice-InvoiceDate + order-payment_days
                          NetAmount   = net
                          TaxAmount   = tax
                          GrossAmount = net + tax
                          Currency    = order-currency
                          Status      = COND #( WHEN block IS INITIAL THEN 'O' ELSE 'B' )
                          BlockReason = block ) )
        ENTITY Item
          UPDATE FIELDS ( Product Unit NetAmount Currency )
          WITH VALUE #( FOR i IN items WHERE ( SupplierInvoice = invoice-SupplierInvoice )
                        LET o = VALUE #( order_items[ item_no = i-PurchaseOrderItem ] OPTIONAL ) IN
                        ( %tky      = i-%tky
                          Product   = o-product_id
                          Unit      = o-unit
                          NetAmount = i-Quantity * i-UnitPrice
                          Currency  = order-currency ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD validateinvoice.
    READ ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
      ENTITY SupplierInvoice FIELDS ( PurchaseOrder SupplierReference ) WITH CORRESPONDING #( keys )
      RESULT DATA(invoices)
      ENTITY SupplierInvoice BY \_Items FIELDS ( PurchaseOrderItem Quantity UnitPrice ) WITH CORRESPONDING #( keys )
      RESULT DATA(items).

    DATA: supplier  TYPE zerp_po_h-supplier_id,
          duplicate TYPE abap_bool.

    LOOP AT invoices INTO DATA(invoice).
      CLEAR: supplier, duplicate.
      SELECT SINGLE FROM zerp_po_h FIELDS supplier_id WHERE po_id = @invoice-PurchaseOrder INTO @supplier.
      SELECT SINGLE FROM zerp_sinv_h FIELDS @abap_true
        WHERE supplier_id = @supplier
          AND supplier_ref = @invoice-SupplierReference
        INTO @duplicate.
      SELECT FROM zerp_po_i FIELDS item_no WHERE po_id = @invoice-PurchaseOrder INTO TABLE @DATA(order_items).

      DATA(error) = COND string(
        WHEN supplier IS INITIAL THEN |Purchase order { invoice-PurchaseOrder } not found|
        WHEN duplicate = abap_true THEN |Supplier invoice { invoice-SupplierReference } already posted|
        WHEN NOT line_exists( items[ SupplierInvoice = invoice-SupplierInvoice ] ) THEN `Invoice has no items` ).

      LOOP AT items INTO DATA(item) WHERE SupplierInvoice = invoice-SupplierInvoice.
        IF error IS NOT INITIAL.
          EXIT.
        ENDIF.
        error = COND #(
          WHEN NOT line_exists( order_items[ item_no = item-PurchaseOrderItem ] )
            THEN |Purchase order item { item-PurchaseOrderItem } not found|
          WHEN item-Quantity <= 0 OR item-UnitPrice <= 0
            THEN |Item { item-PurchaseOrderItem }: quantity and price must be greater than 0| ).
      ENDLOOP.

      IF error IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = invoice-%tky ) TO failed-supplierinvoice.
      APPEND VALUE #( %tky = invoice-%tky %msg = new_message_with_text( text = error ) ) TO reported-supplierinvoice.
    ENDLOOP.
  ENDMETHOD.


  METHOD pay.
    READ ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
      ENTITY SupplierInvoice ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(invoices).

    LOOP AT invoices INTO DATA(invoice).
      IF invoice-Status <> 'O'.
        APPEND VALUE #( %tky = invoice-%tky ) TO failed-supplierinvoice.
        APPEND VALUE #( %tky = invoice-%tky
                        %msg = new_message_with_text(
                                 text = |Supplier invoice { invoice-SupplierInvoice } is blocked or already paid| ) )
          TO reported-supplierinvoice.
        CONTINUE.
      ENDIF.

      MODIFY ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
        ENTITY SupplierInvoice UPDATE FIELDS ( Status )
        WITH VALUE #( ( %tky = invoice-%tky Status = 'P' ) ).

      invoice-Status = 'P'.
      APPEND VALUE #( %tky = invoice-%tky %param = invoice ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD release.
    READ ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
      ENTITY SupplierInvoice ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(invoices).

    LOOP AT invoices INTO DATA(invoice).
      IF invoice-Status <> 'B'.
        APPEND VALUE #( %tky = invoice-%tky ) TO failed-supplierinvoice.
        APPEND VALUE #( %tky = invoice-%tky
                        %msg = new_message_with_text( text = |Supplier invoice { invoice-SupplierInvoice } is not blocked| ) )
          TO reported-supplierinvoice.
        CONTINUE.
      ENDIF.

      MODIFY ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
        ENTITY SupplierInvoice UPDATE FIELDS ( Status BlockReason )
        WITH VALUE #( ( %tky = invoice-%tky Status = 'O' BlockReason = '' ) ).

      invoice-Status = 'O'.
      CLEAR invoice-BlockReason.
      APPEND VALUE #( %tky = invoice-%tky %param = invoice ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD config.
    SELECT SINGLE FROM zerp_config FIELDS config_value WHERE config_key = @key INTO @DATA(value).
    result = value.
  ENDMETHOD.

ENDCLASS.


CLASS lsc_zr_erp_supplierinvoice DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_zr_erp_supplierinvoice IMPLEMENTATION.

  METHOD save_modified.
    DATA(today) = cl_abap_context_info=>get_system_date( ).

    LOOP AT update-supplierinvoice INTO DATA(paid) WHERE %control-Status = if_abap_behv=>mk-on AND Status = 'P'.
      READ ENTITIES OF zr_erp_supplierinvoice IN LOCAL MODE
        ENTITY SupplierInvoice FIELDS ( Supplier InvoiceDate GrossAmount Currency ) WITH VALUE #( ( %tky = paid-%tky ) )
        RESULT DATA(invoices).
      DATA(invoice) = invoices[ 1 ].

      SELECT SINGLE FROM zerp_supplier FIELDS discount_days, discount_pct
        WHERE supplier_id = @invoice-Supplier
        INTO @DATA(terms).

      DATA(discount) = zcl_erp_receipt_calc=>cash_discount( gross         = invoice-GrossAmount
                                                            invoice_date  = invoice-InvoiceDate
                                                            pay_date      = today
                                                            discount_days = terms-discount_days
                                                            discount_pct  = terms-discount_pct ).

      " shortcut: MAX + 1 can collide when two payment runs overlap, move to a number range object when one is maintained
      SELECT SINGLE FROM zerp_spayment FIELDS MAX( spay_id ) INTO @DATA(last_id).
      INSERT zerp_spayment FROM @( VALUE zerp_spayment(
        spay_id         = |SP{ CONV i( last_id+2(8) ) + 1 WIDTH = 8 ALIGN = RIGHT PAD = '0' }|
        sinv_id         = paid-SupplierInvoice
        supplier_id     = invoice-Supplier
        payment_date    = today
        amount          = invoice-GrossAmount - discount
        discount_amount = discount
        currency        = invoice-Currency ) ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
