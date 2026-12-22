@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Goods Receipt'
define root view entity ZR_ERP_GoodsReceipt
  as select from zerp_gr_h
  composition [0..*] of ZR_ERP_GoodsReceiptItem as _Items
{
  key gr_id       as GoodsReceipt,
      po_id       as PurchaseOrder,
      supplier_id as Supplier,
      gr_date     as ReceiptDate,
      created_by  as CreatedBy,

      _Items
}
