@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Purchase Order'
define root view entity ZR_ERP_PurchaseOrder
  as select from zerp_po_h
  composition [0..*] of ZR_ERP_PurchaseOrderItem as _Items
{
  key po_id       as PurchaseOrder,
      supplier_id as Supplier,
      po_date     as OrderDate,
      status      as Status,
      currency    as Currency,
      created_by  as CreatedBy,

      _Items
}
