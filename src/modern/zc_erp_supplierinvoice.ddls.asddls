@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Supplier Invoice - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_SupplierInvoice
  provider contract transactional_query
  as projection on ZR_ERP_SupplierInvoice
{
  key SupplierInvoice,
      Supplier,
      PurchaseOrder,
      SupplierReference,
      InvoiceDate,
      DueDate,
      NetAmount,
      TaxAmount,
      GrossAmount,
      Currency,
      Status,
      BlockReason,

      _Items : redirected to composition child ZC_ERP_SupplierInvoiceItem
}
