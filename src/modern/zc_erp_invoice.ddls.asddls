@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Invoice - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_Invoice
  provider contract transactional_query
  as projection on ZR_ERP_Invoice
{
  key Invoice,
      Delivery,
      SalesOrder,
      Customer,
      InvoiceDate,
      DueDate,
      NetAmount,
      TaxAmount,
      GrossAmount,
      PaidAmount,
      Currency,
      DunningLevel,
      Status,

      _Items : redirected to composition child ZC_ERP_InvoiceItem
}
