@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Invoice Item - Projection'
@Metadata.allowExtensions: true
define view entity ZC_ERP_InvoiceItem
  as projection on ZR_ERP_InvoiceItem
{
  key Invoice,
  key InvoiceItem,
      Product,
      Quantity,
      Unit,
      UnitPrice,
      DiscountPct,
      NetAmount,
      Currency,

      _Invoice : redirected to parent ZC_ERP_Invoice
}
