@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Supplier Invoice'
define root view entity ZR_ERP_SupplierInvoice
  as select from zerp_sinv_h
  composition [0..*] of ZR_ERP_SupplierInvoiceItem as _Items
{
  key sinv_id      as SupplierInvoice,
      supplier_id  as Supplier,
      po_id        as PurchaseOrder,
      supplier_ref as SupplierReference,
      invoice_date as InvoiceDate,
      due_date     as DueDate,
      @Semantics.amount.currencyCode: 'Currency'
      net_amount   as NetAmount,
      @Semantics.amount.currencyCode: 'Currency'
      tax_amount   as TaxAmount,
      @Semantics.amount.currencyCode: 'Currency'
      gross_amount as GrossAmount,
      currency     as Currency,
      status       as Status,
      block_reason as BlockReason,

      _Items
}
