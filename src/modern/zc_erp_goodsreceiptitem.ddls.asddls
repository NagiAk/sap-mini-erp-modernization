@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Goods Receipt Item - Projection'
@Metadata.allowExtensions: true
define view entity ZC_ERP_GoodsReceiptItem
  as projection on ZR_ERP_GoodsReceiptItem
{
  key GoodsReceipt,
  key GoodsReceiptItem,
      PurchaseOrderItem,
      Product,
      Quantity,
      Unit,

      _GoodsReceipt : redirected to parent ZC_ERP_GoodsReceipt
}
