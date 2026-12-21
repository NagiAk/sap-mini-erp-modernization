@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Invoice Item'
define view entity ZR_ERP_InvoiceItem
  as select from zerp_inv_i
  association to parent ZR_ERP_Invoice as _Invoice on $projection.Invoice = _Invoice.Invoice
{
  key invoice_id   as Invoice,
  key item_no      as InvoiceItem,
      product_id   as Product,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity     as Quantity,
      unit         as Unit,
      @Semantics.amount.currencyCode: 'Currency'
      unit_price   as UnitPrice,
      discount_pct as DiscountPct,
      @Semantics.amount.currencyCode: 'Currency'
      net_amount   as NetAmount,
      currency     as Currency,

      _Invoice
}
