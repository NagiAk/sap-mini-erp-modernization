@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sales Order'
define root view entity ZR_ERP_SalesOrder
  as select from zerp_so_h
  composition [0..*] of ZR_ERP_SalesOrderItem as _Items
{
  key order_id    as SalesOrder,
      customer_id as Customer,
      order_date  as OrderDate,
      status      as Status,
      currency    as Currency,
      created_by  as CreatedBy,
      created_on  as CreatedOn,

      _Items
}
