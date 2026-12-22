@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Goods Receipt - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_GoodsReceipt
  provider contract transactional_query
  as projection on ZR_ERP_GoodsReceipt
{
  key GoodsReceipt,
      PurchaseOrder,
      Supplier,
      ReceiptDate,
      CreatedBy,

      _Items : redirected to composition child ZC_ERP_GoodsReceiptItem
}
