CLASS zcl_erp_order_upload DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_row,
             order_ref TYPE string,
             customer  TYPE zerp_so_h-customer_id,
             date      TYPE zerp_so_h-order_date,
             product   TYPE zerp_so_i-product_id,
             quantity  TYPE string,
           END OF ty_row,
           tt_rows TYPE SORTED TABLE OF ty_row WITH NON-UNIQUE KEY order_ref.

    METHODS parse
      IMPORTING file          TYPE string
      RETURNING VALUE(result) TYPE tt_rows.

    METHODS to_quantity
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE zerp_so_i-quantity.
ENDCLASS.


CLASS zcl_erp_order_upload IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(file) = |order_ref;customer_id;order_date;product_id;quantity\n| &&
                 |WEB-1001;C0001;20261201;P0003;10\n| &&
                 |WEB-1001;C0001;20261201;P0004;20\n| &&
                 |WEB-1002;C9999;20261202;P0001;1\n| &&
                 |WEB-1003;C0002;20261202;P9999;5\n| &&
                 |WEB-1004;C0003;20261203;P0002;abc\n| &&
                 |WEB-1005;C0005;20261203;P0008;4|.

    LOOP AT parse( file ) INTO DATA(first) GROUP BY first-order_ref INTO DATA(order).
      MODIFY ENTITIES OF zr_erp_salesorder
        ENTITY SalesOrder
          CREATE FIELDS ( Customer OrderDate )
          WITH VALUE #( ( %cid = 'ORDER' Customer = first-customer OrderDate = first-date ) )
          CREATE BY \_Items FIELDS ( Product Quantity )
          WITH VALUE #( ( %cid_ref = 'ORDER'
                          %target  = VALUE #( FOR row IN GROUP order INDEX INTO i
                                              ( %cid     = |ITEM{ i }|
                                                Product  = row-product
                                                Quantity = to_quantity( row-quantity ) ) ) ) )
        MAPPED DATA(mapped).

      COMMIT ENTITIES RESPONSE OF zr_erp_salesorder
        FAILED DATA(failed) REPORTED DATA(reported).

      IF failed IS INITIAL.
        out->write( |{ first-order_ref }: order { mapped-salesorder[ 1 ]-SalesOrder } created| ).
        CONTINUE.
      ENDIF.

      ROLLBACK ENTITIES.
      LOOP AT reported-salesorder INTO DATA(header_msg).
        out->write( |{ first-order_ref }: { header_msg-%msg->if_message~get_text( ) }| ).
      ENDLOOP.
      LOOP AT reported-item INTO DATA(item_msg).
        out->write( |{ first-order_ref }: { item_msg-%msg->if_message~get_text( ) }| ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD parse.
    SPLIT file AT |\n| INTO TABLE DATA(lines).
    DELETE lines INDEX 1.

    LOOP AT lines INTO DATA(line).
      DATA(row) = VALUE ty_row( ).
      SPLIT line AT ';' INTO row-order_ref row-customer row-date row-product row-quantity.
      INSERT row INTO TABLE result.
    ENDLOOP.
  ENDMETHOD.


  METHOD to_quantity.
    TRY.
        result = text.
      CATCH cx_sy_conversion_error.
        result = 0.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
