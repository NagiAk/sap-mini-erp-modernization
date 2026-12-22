CLASS lhc_invoice DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Invoice RESULT result.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE Invoice.

    METHODS earlynumbering_cba_items FOR NUMBERING
      IMPORTING entities FOR CREATE Invoice\_Items.

    METHODS calculate FOR DETERMINE ON SAVE
      IMPORTING keys FOR Invoice~calculate.

    METHODS validatedelivery FOR VALIDATE ON SAVE
      IMPORTING keys FOR Invoice~validateDelivery.

    METHODS dun FOR MODIFY
      IMPORTING keys FOR ACTION Invoice~dun RESULT result.

    METHODS config
      IMPORTING key           TYPE zerp_config-config_key
      RETURNING VALUE(result) TYPE zerp_inv_i-discount_pct.
ENDCLASS.


CLASS lhc_invoice IMPLEMENTATION.

  METHOD get_global_authorizations.
    result = VALUE #( %create     = if_abap_behv=>auth-allowed
                      %action-dun = if_abap_behv=>auth-allowed ).
  ENDMETHOD.


  METHOD earlynumbering_create.
    " shortcut: MAX + 1 can collide when two sessions create at once, move to a number range object when one is maintained
    SELECT SINGLE FROM zerp_inv_h FIELDS MAX( invoice_id ) INTO @DATA(last_id).
    DATA(next) = CONV i( last_id+2(8) ).

    LOOP AT entities INTO DATA(entity).
      next += 1.
      APPEND VALUE #( %cid    = entity-%cid
                      Invoice = |IV{ next WIDTH = 8 ALIGN = RIGHT PAD = '0' }| ) TO mapped-invoice.
    ENDLOOP.
  ENDMETHOD.


  METHOD earlynumbering_cba_items.
    LOOP AT entities INTO DATA(entity).
      LOOP AT entity-%target INTO DATA(target).
        APPEND VALUE #( %cid        = target-%cid
                        Invoice     = entity-Invoice
                        InvoiceItem = sy-tabix * 10 ) TO mapped-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD calculate.
    READ ENTITIES OF zr_erp_invoice IN LOCAL MODE
      ENTITY Invoice FIELDS ( Delivery ) WITH CORRESPONDING #( keys )
      RESULT DATA(invoices).

    DATA(today) = cl_abap_context_info=>get_system_date( ).

    LOOP AT invoices INTO DATA(invoice).
      SELECT SINGLE FROM zerp_dlv_h AS d
        INNER JOIN zerp_customer AS c ON c~customer_id = d~customer_id
        FIELDS d~order_id, d~customer_id, c~discount_class, c~payment_days, c~currency
        WHERE d~delivery_id = @invoice-Delivery
        INTO @DATA(head).

      SELECT FROM zerp_dlv_i AS d
        INNER JOIN zerp_dlv_h AS h ON h~delivery_id = d~delivery_id
        INNER JOIN zerp_so_i AS o ON o~order_id = h~order_id AND o~item_no = d~order_item
        FIELDS d~product_id, d~unit, d~quantity, o~unit_price, o~currency
        WHERE d~delivery_id = @invoice-Delivery
        ORDER BY d~item_no
        INTO TABLE @DATA(delivered).

      DATA(lines) = VALUE zcl_erp_invoice_calc=>tt_lines( FOR d IN delivered ( quantity   = d-quantity
                                                                              unit_price = d-unit_price ) ).
      DATA(totals) = zcl_erp_invoice_calc=>calculate(
        EXPORTING rates = VALUE #( customer_pct = config( |DISCOUNT_{ head-discount_class }| )
                                   qty_limit    = config( 'QTY_DISC_LIMIT' )
                                   qty_pct      = config( 'QTY_DISC_PCT' )
                                   tax_pct      = config( 'TAX_RATE' ) )
        CHANGING  lines = lines ).

      MODIFY ENTITIES OF zr_erp_invoice IN LOCAL MODE
        ENTITY Invoice
          UPDATE FIELDS ( SalesOrder Customer InvoiceDate DueDate NetAmount TaxAmount GrossAmount Currency Status )
          WITH VALUE #( ( %tky        = invoice-%tky
                          SalesOrder  = head-order_id
                          Customer    = head-customer_id
                          InvoiceDate = today
                          DueDate     = today + head-payment_days
                          NetAmount   = totals-net
                          TaxAmount   = totals-tax
                          GrossAmount = totals-gross
                          Currency    = head-currency
                          Status      = 'O' ) )
          CREATE BY \_Items
          FIELDS ( Product Unit Quantity UnitPrice DiscountPct NetAmount Currency )
          WITH VALUE #( ( %tky    = invoice-%tky
                          %target = VALUE #( FOR l IN lines INDEX INTO i
                                             ( %cid        = |ITEM{ i }|
                                               Product     = delivered[ i ]-product_id
                                               Unit        = delivered[ i ]-unit
                                               Quantity    = l-quantity
                                               UnitPrice   = l-unit_price
                                               DiscountPct = l-discount_pct
                                               NetAmount   = l-net_amount
                                               Currency    = delivered[ i ]-currency ) ) ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD validatedelivery.
    READ ENTITIES OF zr_erp_invoice IN LOCAL MODE
      ENTITY Invoice FIELDS ( Delivery ) WITH CORRESPONDING #( keys )
      RESULT DATA(invoices).

    SELECT delivery_id FROM zerp_dlv_h
      FOR ALL ENTRIES IN @invoices
      WHERE delivery_id = @invoices-Delivery
        AND status = 'O'
      INTO TABLE @DATA(open).

    LOOP AT invoices INTO DATA(invoice).
      IF line_exists( open[ delivery_id = invoice-Delivery ] ).
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = invoice-%tky ) TO failed-invoice.
      APPEND VALUE #( %tky              = invoice-%tky
                      %element-Delivery = if_abap_behv=>mk-on
                      %msg              = new_message_with_text(
                                            text = |Delivery { invoice-Delivery } not found or already invoiced| ) )
        TO reported-invoice.
    ENDLOOP.
  ENDMETHOD.


  METHOD dun.
    READ ENTITIES OF zr_erp_invoice IN LOCAL MODE
      ENTITY Invoice ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(invoices).

    DATA(today) = cl_abap_context_info=>get_system_date( ).
    DATA(thresholds) = VALUE zcl_erp_invoice_calc=>tt_days( ( CONV i( config( 'DUNNING_DAYS_1' ) ) )
                                                           ( CONV i( config( 'DUNNING_DAYS_2' ) ) )
                                                           ( CONV i( config( 'DUNNING_DAYS_3' ) ) ) ).

    LOOP AT invoices INTO DATA(invoice).
      DATA(level) = zcl_erp_invoice_calc=>dunning_level( days_overdue = today - invoice-DueDate
                                                         thresholds   = thresholds ).
      DATA(error) = COND string(
        WHEN invoice-Status <> 'O' OR invoice-PaidAmount >= invoice-GrossAmount
          THEN |Invoice { invoice-Invoice } is not open|
        WHEN level <= invoice-DunningLevel
          THEN |Invoice { invoice-Invoice } needs no new reminder| ).

      IF error IS NOT INITIAL.
        APPEND VALUE #( %tky = invoice-%tky ) TO failed-invoice.
        APPEND VALUE #( %tky = invoice-%tky %msg = new_message_with_text( text = error ) ) TO reported-invoice.
        CONTINUE.
      ENDIF.

      MODIFY ENTITIES OF zr_erp_invoice IN LOCAL MODE
        ENTITY Invoice UPDATE FIELDS ( DunningLevel )
        WITH VALUE #( ( %tky = invoice-%tky DunningLevel = level ) ).

      invoice-DunningLevel = level.
      APPEND VALUE #( %tky = invoice-%tky %param = invoice ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD config.
    SELECT SINGLE FROM zerp_config FIELDS config_value WHERE config_key = @key INTO @DATA(value).
    result = value.
  ENDMETHOD.

ENDCLASS.


CLASS lsc_zr_erp_invoice DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_zr_erp_invoice IMPLEMENTATION.

  METHOD save_modified.
    LOOP AT create-invoice INTO DATA(invoice).
      UPDATE zerp_dlv_h SET status = 'I' WHERE delivery_id = @invoice-Delivery.
    ENDLOOP.

    DATA(today) = cl_abap_context_info=>get_system_date( ).
    LOOP AT update-invoice INTO DATA(dunned) WHERE %control-DunningLevel = if_abap_behv=>mk-on.
      READ ENTITIES OF zr_erp_invoice IN LOCAL MODE
        ENTITY Invoice FIELDS ( DueDate Currency ) WITH VALUE #( ( %tky = dunned-%tky ) )
        RESULT DATA(rows).

      SELECT SINGLE FROM zerp_config FIELDS config_value
        WHERE config_key = @( |DUNNING_FEE_{ dunned-DunningLevel }| )
        INTO @DATA(fee).

      INSERT zerp_dunning FROM @( VALUE zerp_dunning( invoice_id    = dunned-Invoice
                                                      dunning_level = dunned-DunningLevel
                                                      dunning_date  = today
                                                      days_overdue  = today - rows[ 1 ]-DueDate
                                                      fee           = fee
                                                      currency      = rows[ 1 ]-Currency ) ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
