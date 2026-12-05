-- Record today's deletion behaviour, computed — never typed.
update privacy.table_inventory i set on_user_delete = p.path
  from privacy.user_deletion_paths() p where p.tbl = i.table_name;

insert into privacy.storage_inventory (bucket, personal, subject, data_category, purpose, deletion_dependency) values
  ('profile-media', true, 'user', 'profile_media', 'profile photo bytes; private, signed, non-cached (rule 47)',
   'NOT reached by any database cascade: objects must be removed by the deletion lifecycle itself');

insert into privacy.processor_inventory (c17_id, processor, data_flows, status, active_in_dev, active_in_production) values
  ('X1', 'Supabase — operational logs', 'opaque ids and correlation ids only (rule 50); stored outside Canada', 'accepted D-M5-04', true, false),
  ('X2', 'Supabase — platform telemetry', 'service metadata and performance data', 'accepted', true, false),
  ('X3', 'Supabase — Edge Function execution', 'every request; pinned to ca-central-1, placement not guaranteed (CR-053)', 'mitigated; CR-053 (b) open', true, false),
  ('X4', 'Supabase — object CDN', 'profile photos; signed, non-cached', 'mitigated to in-region', true, false),
  ('X5', 'Google Firebase Cloud Messaging', 'device tokens; content-free notification payloads', 'open — DEV proven; production sender and terms outstanding', true, false),
  ('X6', 'Google Crashlytics', 'crash reports', 'open — not wired', false, false),
  ('X7', 'Google Analytics for Firebase', 'analytics events', 'open — not wired', false, false),
  ('X8', 'Age-assurance provider', 'assurance attempts and artefacts', 'blocked — M0 C3', false, false),
  ('X9', 'External counsel', 'the counsel fact pack; no production personal data', 'not engaged', false, false),
  ('X10', 'fr-CA translation provider', 'UI strings only', 'not engaged', false, false),
  ('X11', 'LiveKit (a–e: media, signalling, metadata, support access, subprocessors)', 'call media (E2EE), signalling, call metadata', 'DEV self-hosted only; ten contractual questions open', true, false),
  ('X12', 'Google Maps Platform — Places (a) and photos (b)', 'area-scoped venue search; photo fetch exposes the device IP (b)', 'DEV only; written terms outstanding', true, false),
  ('X13', 'Independent penetration-test assessor', 'none until engaged', 'selection begun, not engaged', false, false),
  ('X14', 'Google Compute Engine — temporary US latency probes', 'synthetic tokens only', 'executed and deleted 2026-11-19', false, false),
  ('X15', 'Twilio (SMS) — trusted-contact delivery CANDIDATE', 'a trusted contact''s phone number and the approved neutral message', 'candidate under evaluation (M9-C); not integrated; production delivery fails closed', false, false),
  ('X16', 'Twilio SendGrid (email) — trusted-contact delivery CANDIDATE', 'a trusted contact''s email address and the approved neutral message', 'candidate under evaluation (M9-C); not integrated', false, false),
  ('X17', 'Google Play Age Signals (and Apple Declared Age Range)', 'the platform''s age-range assertion; persisted only where policy permits (rule 66)', 'boundary built, NO native integration wired (M11/M12); DEV rows record availability only — 0 returned values stored; provider-specific storage limits to be obtained before any period is chosen', false, false);
