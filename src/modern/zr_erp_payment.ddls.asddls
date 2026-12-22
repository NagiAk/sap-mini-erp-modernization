@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Payment'
define root view entity ZR_ERP_Payment
  as select from zerp_payment
{
  key payment_id     as Payment,
      invoice_id     as Invoice,
      customer_id    as Customer,
      payment_date   as PaymentDate,
      @Semantics.amount.currencyCode: 'Currency'
      amount         as Amount,
      currency       as Currency,
      bank_reference as BankReference
}
