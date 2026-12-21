@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Invoice'
define root view entity ZR_ERP_Invoice
  as select from zerp_inv_h
  composition [0..*] of ZR_ERP_InvoiceItem as _Items
{
  key invoice_id    as Invoice,
      delivery_id   as Delivery,
      order_id      as SalesOrder,
      customer_id   as Customer,
      invoice_date  as InvoiceDate,
      due_date      as DueDate,
      @Semantics.amount.currencyCode: 'Currency'
      net_amount    as NetAmount,
      @Semantics.amount.currencyCode: 'Currency'
      tax_amount    as TaxAmount,
      @Semantics.amount.currencyCode: 'Currency'
      gross_amount  as GrossAmount,
      @Semantics.amount.currencyCode: 'Currency'
      paid_amount   as PaidAmount,
      currency      as Currency,
      dunning_level as DunningLevel,
      status        as Status,

      _Items
}
