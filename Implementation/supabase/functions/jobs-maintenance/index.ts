/**
 * jobs-maintenance — scheduled compliance and housekeeping jobs.
 *
 * Four jobs, each policy-driven and each failing closed where policy is undefined:
 *   1. artefact destruction      — FDD E5, the obligation that must be evidenced
 *   2. expire stale attempts     — stops users stranded in `pending`
 *   3. abandoned unverified      — rule 14, policy-driven retention
 *   4. prune telemetry           — rule 52, operational retention
 *
 * Invoked by a scheduler, not a user. Authenticated by shared secret.
 *
 * Job 1 is the one that matters: a destruction schedule that nothing executes is a
 * schedule in name only, and "we had a policy" is not a defence.
 */

import { assertRegionPinned, serviceClient } from "../_shared/domain.ts";
import { log, logError, newCorrelationId } from "../_shared/log.ts";
import { provider } from "../_shared/assurance.ts";
import { jobRefusal, jobSecretValid } from "../_shared/secret.ts";

interface JobResult {
  job: string;
  processed: number;
  failed: number;
  skipped_reason?: string;
}

Deno.serve(async (req: Request): Promise<Response> => {
  const correlationId = newCorrelationId();

  // This function authenticates by shared secret and so does not go through
  // serve(); the region guard must therefore be called explicitly. Without it the
  // function executes wherever the caller's x-region header says (D-M5-06).
  try {
    assertRegionPinned("jobs-maintenance");
  } catch {
    return new Response(JSON.stringify({ error: "region_not_pinned" }), {
      status: 503,
      headers: { "content-type": "application/json" },
    });
  }

  // M11-F F4/F5: timing-safe comparison and the one shared job refusal.
  if (!(await jobSecretValid(req))) {
    log.warn("jobs.unauthenticated", { correlation_id: correlationId });
    return jobRefusal();
  }

  const db = serviceClient();
  const results: JobResult[] = [];

  results.push(await runDestruction(db, correlationId));
  results.push(await runExpireAttempts(db, correlationId));
  results.push(await runAbandonedUnverified(db, correlationId));
  results.push(await runPruneTelemetry(db, correlationId));

  const failed = results.reduce((n, r) => n + r.failed, 0);
  log.info("jobs.completed", {
    correlation_id: correlationId,
    count: results.reduce((n, r) => n + r.processed, 0),
    status: failed === 0 ? "ok" : "partial",
  });

  return new Response(JSON.stringify({ results }), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
});

/**
 * Ask the provider to destroy each due artefact, and confirm only on a confirmed
 * response. An unconfirmed destruction stays in the queue and stays visible as overdue —
 * marking it destroyed on an unconfirmed response would be the compliance equivalent of
 * fabricating precision.
 */
async function runDestruction(
  db: ReturnType<typeof serviceClient>,
  correlationId: string,
): Promise<JobResult> {
  let processed = 0;
  let failed = 0;

  const { data: due, error } = await db
    .schema("app")
    .from("assurance_destruction_due")
    .select("id, provider_ref, artefact_custody")
    .limit(200);

  if (error) {
    logError("jobs.destruction_queue_failed", error, { correlation_id: correlationId });
    return { job: "artefact_destruction", processed: 0, failed: 1 };
  }

  const p = provider();

  for (const row of due ?? []) {
    try {
      await db.schema("app").rpc("request_artefact_destruction", {
        p_result_id: row.id,
        p_correlation_id: correlationId,
      });

      if (row.artefact_custody === "provider_held") {
        const { confirmed } = await p.requestDestruction(row.provider_ref as string);
        if (!confirmed) {
          await db.schema("app").rpc("record_destruction_failure", {
            p_result_id: row.id,
            p_error_code: "provider_declined",
          });
          failed++;
          continue;
        }
      }

      await db.schema("app").rpc("confirm_artefact_destroyed", {
        p_result_id: row.id,
        p_actor_type: "job",
        p_reason: "scheduled destruction, provider confirmed",
      });
      processed++;
    } catch (err) {
      // Error CODE only: a provider message can echo back the artefact (rule 50).
      await db.schema("app").rpc("record_destruction_failure", {
        p_result_id: row.id,
        p_error_code: "provider_error",
      });
      logError("jobs.destruction_item_failed", err, { correlation_id: correlationId });
      failed++;
    }
  }

  // The number that matters is not how many we destroyed but how many are overdue.
  const { data: posture } = await db
    .schema("app")
    .from("guardrail_destruction_posture")
    .select("outstanding, overdue")
    .maybeSingle();

  log.info("jobs.destruction_posture", {
    correlation_id: correlationId,
    count: posture?.overdue ?? 0,
    status: (posture?.overdue ?? 0) > 0 ? "overdue_present" : "clear",
  });

  return { job: "artefact_destruction", processed, failed };
}

async function runExpireAttempts(
  db: ReturnType<typeof serviceClient>,
  correlationId: string,
): Promise<JobResult> {
  const { data, error } = await db.schema("app").rpc("expire_assurance_attempts", {
    p_limit: 500,
  });
  if (error) {
    logError("jobs.expire_attempts_failed", error, { correlation_id: correlationId });
    return { job: "expire_attempts", processed: 0, failed: 1 };
  }
  return { job: "expire_attempts", processed: typeof data === "number" ? data : 0, failed: 0 };
}

/**
 * Policy-driven, per jurisdiction. Where no retention period is established the database
 * function raises and this job records a SKIP rather than deleting on an assumed period
 * (rule 14, rule 52). A skip is the correct outcome: deleting accounts on a guessed
 * schedule is worse than not deleting them yet.
 */
async function runAbandonedUnverified(
  db: ReturnType<typeof serviceClient>,
  correlationId: string,
): Promise<JobResult> {
  let processed = 0;
  let skipped = 0;

  const { data: jurisdictions } = await db
    .schema("policy")
    .from("jurisdiction_names")
    .select("code");

  for (const j of jurisdictions ?? []) {
    const { data, error } = await db.schema("app").rpc("delete_abandoned_unverified", {
      p_jurisdiction: j.code,
      p_limit: 200,
    });
    if (error) {
      // Expected where retention is not yet established. Not a failure of the job.
      skipped++;
      continue;
    }
    processed += typeof data === "number" ? data : 0;
  }

  log.info("jobs.abandoned_unverified", {
    correlation_id: correlationId,
    count: processed,
    status: skipped > 0 ? "some_jurisdictions_undefined" : "ok",
  });

  // A skip is not a failure: where retention is not yet established, NOT deleting is the
  // correct outcome (rule 14, rule 52).
  return {
    job: "abandoned_unverified",
    processed,
    failed: 0,
    skipped_reason: skipped > 0 ? "retention_period_undefined" : undefined,
  };
}

async function runPruneTelemetry(
  db: ReturnType<typeof serviceClient>,
  correlationId: string,
): Promise<JobResult> {
  const { data, error } = await db.schema("app").rpc("prune_latency_samples");
  if (error) {
    // Fails closed where operational retention is undefined.
    log.info("jobs.prune_telemetry_skipped", { correlation_id: correlationId });
    return {
      job: "prune_telemetry",
      processed: 0,
      failed: 0,
      skipped_reason: "retention_period_undefined",
    };
  }
  return { job: "prune_telemetry", processed: typeof data === "number" ? data : 0, failed: 0 };
}
