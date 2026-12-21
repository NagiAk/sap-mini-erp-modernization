@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sales Order Item - Projection'
@Metadata.allowExtensions: true
define view entity ZC_ERP_SalesOrderItem
  as projection on ZR_ERP_SalesOrderItem
{
  key SalesOrder,
  key SalesOrderItem,
      Product,
      Quantity,
      Unit,
      UnitPrice,
      Currency,

      _SalesOrder : redirected to parent ZC_ERP_SalesOrder
}
