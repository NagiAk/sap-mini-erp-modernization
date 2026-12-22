@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Supplier Invoice Item - Projection'
@Metadata.allowExtensions: true
define view entity ZC_ERP_SupplierInvoiceItem
  as projection on ZR_ERP_SupplierInvoiceItem
{
  key SupplierInvoice,
  key SupplierInvoiceItem,
      PurchaseOrderItem,
      Product,
      Quantity,
      Unit,
      UnitPrice,
      NetAmount,
      Currency,

      _SupplierInvoice : redirected to parent ZC_ERP_SupplierInvoice
}
