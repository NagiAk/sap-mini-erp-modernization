@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Payment - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_Payment
  provider contract transactional_query
  as projection on ZR_ERP_Payment
{
  key Payment,
      Invoice,
      Customer,
      PaymentDate,
      Amount,
      Currency,
      BankReference
}
