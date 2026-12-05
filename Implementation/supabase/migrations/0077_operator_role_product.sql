-- 0077_operator_role_product.sql — M10-C. A third operator role: `product_lead`.
--
-- Analytics and experiment flags are not moderation work, and moderators do not need them
-- (least privilege). The role's permissions are granted in 0078: a new enum value cannot be
-- USED in the transaction that adds it, and every migration here is one transaction.
--
-- A product lead is an OPERATOR like the others (0076): resolved from an auth subject and
-- issuer, never a consumer account, checked server-side on every call.

begin;

alter type app.operator_role add value if not exists 'product_lead';

commit;
