CLASS zcl_erp_reorder_calc DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_product,
             product_id    TYPE zerp_product-product_id,
             supplier_id   TYPE zerp_product-supplier_id,
             stock         TYPE zerp_stock-quantity,
             on_order      TYPE zerp_stock-quantity,
             reorder_point TYPE zerp_product-reorder_point,
             reorder_qty   TYPE zerp_product-reorder_qty,
           END OF ty_product,
           tt_products TYPE STANDARD TABLE OF ty_product WITH EMPTY KEY.

    CLASS-METHODS proposals
      IMPORTING products      TYPE tt_products
      RETURNING VALUE(result) TYPE tt_products.
ENDCLASS.


CLASS zcl_erp_reorder_calc IMPLEMENTATION.

  METHOD proposals.
    LOOP AT products INTO DATA(product) WHERE supplier_id IS NOT INITIAL.
      IF product-stock + product-on_order < product-reorder_point.
        APPEND product TO result.
      ENDIF.
    ENDLOOP.
    SORT result BY supplier_id product_id.
  ENDMETHOD.

ENDCLASS.
