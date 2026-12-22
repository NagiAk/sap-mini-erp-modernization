CLASS ltc_calculate DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS discounts_add_up FOR TESTING.
    METHODS tax_is_rounded_once FOR TESTING.
    METHODS dunning_level_by_days FOR TESTING.
    METHODS payment_checks FOR TESTING.
ENDCLASS.


CLASS ltc_calculate IMPLEMENTATION.

  METHOD discounts_add_up.
    DATA(lines) = VALUE zcl_erp_invoice_calc=>tt_lines( ( quantity = 150 unit_price = 10 )
                                                        ( quantity = 10  unit_price = 10 ) ).
    DATA(totals) = zcl_erp_invoice_calc=>calculate(
      EXPORTING rates = VALUE #( customer_pct = 10 qty_limit = 100 qty_pct = 3 tax_pct = 20 )
      CHANGING  lines = lines ).

    cl_abap_unit_assert=>assert_equals( act = lines[ 1 ]-discount_pct exp = 13 ).
    cl_abap_unit_assert=>assert_equals( act = lines[ 2 ]-discount_pct exp = 10 ).
    cl_abap_unit_assert=>assert_equals( act = totals-net exp = '1395.00' ).
    cl_abap_unit_assert=>assert_equals( act = totals-gross exp = '1674.00' ).
  ENDMETHOD.

  METHOD tax_is_rounded_once.
    DATA(lines) = VALUE zcl_erp_invoice_calc=>tt_lines( ( quantity = 1 unit_price = '0.33' )
                                                        ( quantity = 1 unit_price = '0.33' )
                                                        ( quantity = 1 unit_price = '0.33' ) ).
    DATA(totals) = zcl_erp_invoice_calc=>calculate( EXPORTING rates = VALUE #( tax_pct = 20 qty_limit = 100 )
                                                    CHANGING  lines = lines ).

    cl_abap_unit_assert=>assert_equals( act = totals-tax exp = '0.20' ).
  ENDMETHOD.

  METHOD dunning_level_by_days.
    DATA(thresholds) = VALUE zcl_erp_invoice_calc=>tt_days( ( 7 ) ( 21 ) ( 45 ) ).
    cl_abap_unit_assert=>assert_equals( act = zcl_erp_invoice_calc=>dunning_level( days_overdue = 5  thresholds = thresholds ) exp = 0 ).
    cl_abap_unit_assert=>assert_equals( act = zcl_erp_invoice_calc=>dunning_level( days_overdue = 10 thresholds = thresholds ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = zcl_erp_invoice_calc=>dunning_level( days_overdue = 30 thresholds = thresholds ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = zcl_erp_invoice_calc=>dunning_level( days_overdue = 50 thresholds = thresholds ) exp = 3 ).
  ENDMETHOD.

  METHOD payment_checks.
    cl_abap_unit_assert=>assert_initial(
      zcl_erp_invoice_calc=>payment_error( amount = 100 invoice_status = 'O' open_amount = 100 duplicate = abap_false ) ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_invoice_calc=>payment_error( amount = 100 invoice_status = 'O' open_amount = 100 duplicate = abap_true )
      exp = `Bank reference already posted` ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_invoice_calc=>payment_error( amount = 100 invoice_status = 'P' open_amount = 0 duplicate = abap_false )
      exp = `Invoice not found or not open` ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_erp_invoice_calc=>payment_error( amount = 0 invoice_status = 'O' open_amount = 100 duplicate = abap_false )
      exp = `Amount must be greater than 0` ).
    cl_abap_unit_assert=>assert_char_cp(
      act = zcl_erp_invoice_calc=>payment_error( amount = '100.01' invoice_status = 'O' open_amount = 100 duplicate = abap_false )
      exp = `Amount is more than the open*` ).
  ENDMETHOD.

ENDCLASS.
