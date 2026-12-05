import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { classify, requireUuid, SqlState } from "./game.ts";
import { type Caller, DomainError } from "./domain.ts";

const caller: Caller = {
  userId: "00000000-0000-0000-0000-0000000000aa",
  jurisdictionCode: "CA-ON",
  ageEligibilityState: "eligible",
  accountVerified: true,
  verificationState: "unverified",
  comfortCeiling: "flirty",
  locale: "en-CA",
  correlationId: "00000000-0000-0000-0000-0000000000cc",
};

Deno.test("no_data_found is P0002, not 02000", () => {
  // `raise ... using errcode = 'no_data_found'` inside PL/pgSQL raises the PL/pgSQL
  // condition, whose SQLSTATE is P0002. Mapping only 02000 meant every "no such round"
  // and every exhausted catalogue returned 500 instead of its intended status — which the
  // hosted run caught and the local suites could not, because they call the functions
  // directly and never see an HTTP status.
  assertEquals(SqlState.noData, "P0002");
  assertEquals(SqlState.noDataStandard, "02000");
});

Deno.test("classify maps a known SQLSTATE to its stable code", () => {
  const err = Object.assign(new Error("no such round"), { code: "P0002" });
  assertThrows(
    () => classify(err, "test", caller, { [SqlState.noData]: new DomainError("not_found", 404) }),
    DomainError,
    "not_found",
  );
});

Deno.test("an UNMAPPED database error becomes internal, never a guessed status", () => {
  // A default of "conflict" would turn a genuine fault into a 409 a client retries for
  // ever. The error is logged by code and type; its message never reaches the response.
  const err = Object.assign(new Error("connection reset"), { code: "08006" });
  assertThrows(
    () => classify(err, "test", caller, { [SqlState.noData]: new DomainError("not_found", 404) }),
    DomainError,
    "internal",
  );
});

Deno.test("identifiers are validated as uuids before they reach a query", () => {
  assertEquals(
    requireUuid("3a318b0f-419b-420d-9e05-231ed6ebca3a", "session_id"),
    "3a318b0f-419b-420d-9e05-231ed6ebca3a",
  );
  assertThrows(() => requireUuid("INSERT 0 0", "match_id"), DomainError, "match_id_required_uuid");
  assertThrows(() => requireUuid(undefined, "session_id"), DomainError, "session_id_required_uuid");
});
