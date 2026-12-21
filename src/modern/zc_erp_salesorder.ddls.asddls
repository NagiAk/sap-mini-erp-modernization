@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sales Order - Projection'
@Metadata.allowExtensions: true
define root view entity ZC_ERP_SalesOrder
  provider contract transactional_query
  as projection on ZR_ERP_SalesOrder
{
  key SalesOrder,
      Customer,
      OrderDate,
      Status,
      Currency,
      CreatedBy,
      CreatedOn,

      _Items : redirected to composition child ZC_ERP_SalesOrderItem
}
