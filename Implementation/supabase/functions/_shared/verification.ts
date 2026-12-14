/**
 * verification.ts — 0140 (CR-085). The domain refusals of video verification, as HTTP answers. Each is the SERVER's
 * own decision (rule 6); the client explains it and decides nothing.
 */
import { DomainError } from "./domain.ts";
import { sqlState } from "./game.ts";

const REFUSALS: Readonly<Record<string, [string, number]>> = {
  TWV01: ["feature_unavailable", 403],
  TWV02: ["notice_outdated", 409],
  TWV03: ["video_consent_required", 409],
  TWV04: ["consent_required", 409],
  TWV05: ["not_eligible", 403],
  TWV06: ["no_approved_photo", 409],
  TWV07: ["awaiting_review", 409],
  TWV08: ["too_many_attempts", 429],
  TWV09: ["content_type_invalid", 400],
  TWV10: ["attempt_not_open", 409],
  TWV11: ["reward_unavailable", 403],
  TWV12: ["reward_not_earned", 404],
  TWV13: ["reward_already_redeemed", 409],
  TWV14: ["dev_only", 403],
};

/** Maps a TWV refusal to its answer; anything else is rethrown unchanged. */
export function verificationRefusal(err: unknown): never {
  const state = sqlState(err);
  const hit = state ? REFUSALS[state] : undefined;
  if (hit) throw new DomainError(hit[0], hit[1]);
  throw err;
}

/** The two consent kinds, exactly as the database names them. */
export function consentKind(value: unknown): "video_verification" | "ai_training" | null {
  return value === "video_verification" || value === "ai_training" ? value : null;
}
