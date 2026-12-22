@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Purchase Order Item'
define view entity ZR_ERP_PurchaseOrderItem
  as select from zerp_po_i
  association to parent ZR_ERP_PurchaseOrder as _PurchaseOrder on $projection.PurchaseOrder = _PurchaseOrder.PurchaseOrder
{
  key po_id        as PurchaseOrder,
  key item_no      as PurchaseOrderItem,
      product_id   as Product,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity     as Quantity,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      received_qty as ReceivedQuantity,
      unit         as Unit,
      @Semantics.amount.currencyCode: 'Currency'
      unit_price   as UnitPrice,
      currency     as Currency,

      _PurchaseOrder
}
