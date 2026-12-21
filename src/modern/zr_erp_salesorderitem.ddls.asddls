@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sales Order Item'
define view entity ZR_ERP_SalesOrderItem
  as select from zerp_so_i
  association to parent ZR_ERP_SalesOrder as _SalesOrder on $projection.SalesOrder = _SalesOrder.SalesOrder
{
  key order_id   as SalesOrder,
  key item_no    as SalesOrderItem,
      product_id as Product,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity   as Quantity,
      unit       as Unit,
      @Semantics.amount.currencyCode: 'Currency'
      unit_price as UnitPrice,
      currency   as Currency,

      _SalesOrder
}
