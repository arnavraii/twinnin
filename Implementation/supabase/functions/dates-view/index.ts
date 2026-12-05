/**
 * dates-view — M9-A. The whole date-plan surface, in one authoritative read.
 *
 * **The client renders this and computes nothing** (rule 6): not whether an option is
 * eligible, not whether the plan is confirmed, not whether a notice is still outstanding.
 * Each is a server decision, and a client that recomputed any of them would be a second
 * opinion that can disagree with the first — which on a drinking-age gate means showing
 * somebody a date they cannot lawfully be offered.
 *
 * **It also answers "is there a plan at all".** With no `plan_id` it returns the
 * connection's current plan, which is how the chat surface decides whether "Plan a date"
 * opens a new plan or an existing one, without the client keeping its own idea of what
 * exists.
 *
 * **Venue prices are not here, and that is deliberate.** M9-A has no pricing, and when
 * M9-B adds it the amount travels with its own currency and is never converted (FDD A5).
 * A `price` field with no currency beside it is how an in-app conversion gets invented.
 */

import { type Caller, type Db, DomainError, json, serve } from "../_shared/domain.ts";
import { body, classify, requirePost, requireUuid, SqlState } from "../_shared/game.ts";

interface ViewRow {
  plan_id: string;
  connection_id: string;
  state: string;
  selected_option_id: string | null;
  option_id: string | null;
  sort_order: number | null;
  proposed_by_me: boolean | null;
  venue_name: string | null;
  venue_address: string | null;
  venue_hours: string | null;
  venue_currency: string | null;
  venue_jurisdiction: string | null;
  venue_source: string | null;
  date_type: string | null;
  proposed_at: string | null;
  note: string | null;
  eligible: boolean | null;
  gate_reason: string | null;
  minimum_age: number | null;
  requires_cross_border: boolean | null;
  i_acknowledged: boolean | null;
  they_acknowledged: boolean | null;
  my_vote: boolean | null;
  their_vote: boolean | null;
  alcohol_involved: boolean | null;
  alcohol_source: string | null;
}

interface CurrentRow {
  plan_id: string;
  state: string;
  selected_option_id: string | null;
}

serve(
  { name: "dates-view", requiresAgeEligibility: true },
  async (req: Request, caller: Caller, db: Db): Promise<Response> => {
    // POST WITH A BODY, like every other endpoint in this codebase. The client transport
    // has one verb on purpose, and a read that needed its own path through it would be the
    // start of two ways to call the server.
    requirePost(req);
    const b = await body<{ plan_id?: string; conversation_id?: string }>(req);
    const planId = b.plan_id ?? null;
    const conversationId = b.conversation_id ?? null;

    // ---------------------------------------------------------------- current plan
    if (!planId) {
      const id = requireUuid(conversationId ?? undefined, "conversation_id");
      let current: CurrentRow[] = [];
      try {
        current = await db.callFn("app.current_date_plan", {
          p_actor: caller.userId,
          p_conversation_id: id,
        });
      } catch (err) {
        classify(err, "dates.current", caller, {
          [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
          [SqlState.noData]: new DomainError("not_found", 404),
          [SqlState.noDataStandard]: new DomainError("not_found", 404),
        });
      }
      const c = current[0];
      // NO PLAN IS A STATE, not an error. The connection simply has no date planned, which
      // is what most connections look like most of the time.
      return json(c ? { plan: c } : { plan: null });
    }

    // ---------------------------------------------------------------- one plan
    const id = requireUuid(planId, "plan_id");
    let rows: ViewRow[] = [];
    try {
      rows = await db.callFn("app.date_plan_view", {
        p_actor: caller.userId,
        p_plan_id: id,
      });
    } catch (err) {
      classify(err, "dates.view", caller, {
        [SqlState.insufficientPrivilege]: new DomainError("date_plan_unavailable", 403),
        [SqlState.noData]: new DomainError("not_found", 404),
        [SqlState.noDataStandard]: new DomainError("not_found", 404),
      });
    }

    // A plan with no options returns a plan and an empty list — the projection is one row
    // per option, so the plan's own fields come from the first row where there is one.
    const first = rows[0];
    return json({
      plan: first
        ? {
          plan_id: first.plan_id,
          connection_id: first.connection_id,
          state: first.state,
          selected_option_id: first.selected_option_id,
        }
        : { plan_id: id, state: "open", selected_option_id: null },
      options: rows
        .filter((r) => r.option_id !== null)
        .map((r) => ({
          option_id: r.option_id,
          sort_order: r.sort_order,
          proposed_by_me: r.proposed_by_me,
          venue_name: r.venue_name,
          venue_address: r.venue_address,
          // Null is a real answer: plenty of venues publish no hours, and a surface that
          // assumes they do renders an empty row or invents one.
          venue_hours: r.venue_hours,
          venue_currency: r.venue_currency,
          venue_jurisdiction: r.venue_jurisdiction,
          // WHERE THE VENUE CAME FROM. A Google venue's name and hours are not in this
          // response at all — they are fetched by the surface at render time — and without
          // this field the client cannot know to fetch them (found on device, M9-B).
          venue_source: r.venue_source,
          date_type: r.date_type,
          proposed_at: r.proposed_at,
          note: r.note,
          eligible: r.eligible,
          gate_reason: r.gate_reason,
          minimum_age: r.minimum_age,
          requires_cross_border: r.requires_cross_border,
          i_acknowledged: r.i_acknowledged,
          they_acknowledged: r.they_acknowledged,
          my_vote: r.my_vote,
          // VISIBLE BY DESIGN (FDD B4). A vote is coordination rather than a private
          // consent decision, and is deliberately unlike Keep Talking.
          their_vote: r.their_vote,
          // The classification and which input decided it, so the surface can
          // say why an option is gated without the client computing anything.
          alcohol_involved: r.alcohol_involved,
          alcohol_source: r.alcohol_source,
        })),
    });
  },
);
