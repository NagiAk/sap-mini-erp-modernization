@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Purchase Order Item - Projection'
@Metadata.allowExtensions: true
define view entity ZC_ERP_PurchaseOrderItem
  as projection on ZR_ERP_PurchaseOrderItem
{
  key PurchaseOrder,
  key PurchaseOrderItem,
      Product,
      Quantity,
      ReceivedQuantity,
      Unit,
      UnitPrice,
      Currency,

      _PurchaseOrder : redirected to parent ZC_ERP_PurchaseOrder
}
