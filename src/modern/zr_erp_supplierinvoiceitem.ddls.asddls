@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Supplier Invoice Item'
define view entity ZR_ERP_SupplierInvoiceItem
  as select from zerp_sinv_i
  association to parent ZR_ERP_SupplierInvoice as _SupplierInvoice on $projection.SupplierInvoice = _SupplierInvoice.SupplierInvoice
{
  key sinv_id    as SupplierInvoice,
  key item_no    as SupplierInvoiceItem,
      po_item    as PurchaseOrderItem,
      product_id as Product,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity   as Quantity,
      unit       as Unit,
      @Semantics.amount.currencyCode: 'Currency'
      unit_price as UnitPrice,
      @Semantics.amount.currencyCode: 'Currency'
      net_amount as NetAmount,
      currency   as Currency,

      _SupplierInvoice
}
