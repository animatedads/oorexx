/* rules_customers.cls -- application classes for t37_rule_library and
   st23_rule_library (v0.65): a customer hierarchy, as Tom Dyer's example,
   with rules associated with it from outside (the classes are not changed).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
::class Customer public
::attribute age get
::attribute debt get
::method init
  expose age debt
  use strict arg age = 30, debt = 2
::class PersonalCustomer public subclass Customer
::class PremiumCustomer public subclass PersonalCustomer
::class CorporateCustomer public subclass Customer
::class Audited public mixinclass Object
::class AuditedCorporate public subclass CorporateCustomer inherit Audited
