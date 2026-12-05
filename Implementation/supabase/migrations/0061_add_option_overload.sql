-- 0061_add_option_overload.sql
-- M9-A. Resolves the `add_date_option` overload created by 0060.
--
-- THE PROBLEM. 0060 added `p_alcohol_declared` with a DEFAULT, which created an OVERLOAD
-- rather than a replacement: PostgreSQL refuses every six-argument call as ambiguous
-- (`function ... is not unique`), and every existing caller used six.
--
-- WHY THE SIX-ARGUMENT FORM GOES, AND NOT THE SEVEN. While both exist, a caller that omits
-- the declaration can resolve to the version that CANNOT GATE A CUSTOM OPTION — which is
-- exactly the bypass 0059 and 0060 close. Removing the seven-argument form instead would
-- keep the hole. Removing the default is not possible: PostgreSQL refuses to drop parameter
-- defaults from an existing function.
--
-- AFTER THIS, A SIX-ARGUMENT CALL STILL WORKS and binds to the seven-argument form with
-- `p_alcohol_declared = null`, which the classifier reads as "no declaration". Non-alcohol
-- types are unaffected; a `custom` option arriving without a declaration is REFUSED rather
-- than silently treated as harmless. The old path fails closed.
--
-- NO ENTRY IN DESTRUCTIVE-APPROVALS.md, deliberately. That ledger records authorized
-- removal of data-bearing schema — the one precedent is a dropped COLUMN. This removes a
-- function SIGNATURE created four migrations ago in this same unreleased milestone; no data
-- exists in it, and the body lives on in the seven-argument form. Writing an authorization
-- nobody gave would make that ledger worthless for the cases it exists for.

begin;

drop function if exists app.add_date_option(uuid, uuid, uuid, text, timestamptz, text);

commit;
