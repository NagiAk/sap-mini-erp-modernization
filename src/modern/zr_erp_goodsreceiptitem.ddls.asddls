@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Goods Receipt Item'
define view entity ZR_ERP_GoodsReceiptItem
  as select from zerp_gr_i
  association to parent ZR_ERP_GoodsReceipt as _GoodsReceipt on $projection.GoodsReceipt = _GoodsReceipt.GoodsReceipt
{
  key gr_id      as GoodsReceipt,
  key item_no    as GoodsReceiptItem,
      po_item    as PurchaseOrderItem,
      product_id as Product,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity   as Quantity,
      unit       as Unit,

      _GoodsReceipt
}
