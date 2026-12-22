@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Purchase Order - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_PurchaseOrder
  provider contract transactional_query
  as projection on ZR_ERP_PurchaseOrder
{
  key PurchaseOrder,
      Supplier,
      OrderDate,
      Status,
      Currency,
      CreatedBy,

      _Items : redirected to composition child ZC_ERP_PurchaseOrderItem
}
