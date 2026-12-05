# Twinnin DEV build — for the product owner's own testing

**Current:** `twinnin-dev-2026-11-26d.apk`: all 151 M11-H fr-CA strings final, Game Now teardown fix, compact in-call controls
* SHA-256: `645c9cdd490a04166a592e7eb36ea3960a9a9ce6e1ce69ccef58cf99ea09ff22`
* Built 2026-11-26 (final DEV-readiness).

Superseded: `twinnin-dev-2026-11-26c.apk`, SHA-256 `4141dc61c9784d5e57a578fdb656c70cced45166c8d052a7c01ecf7b00b5e384`.
Superseded: `twinnin-dev-2026-11-26b.apk` (checkpoint 2), SHA-256
`6d205c1573449ff9591b1ccf9d36782a357a71d0c105c8f8c645660ad01a0651`.
Superseded: `twinnin-dev-2026-11-26.apk` (checkpoint 1), SHA-256
`f49f46ff1d5bc34a388c1db5f385d175ad263a86b72804b8ef596fefb01ef2c3`.

**What it is:**
* A release-mode Android build pinned to the **DEV** project (`TWINNIN_BUILD_TARGET=dev`, ca-central-1).
* It holds only the publishable key. It was scanned: no service-role key, database URL or management token is inside.
* No review session is compiled in: you sign in yourself.

**It cannot silently become the offline fixture app.** A release build with no API configuration refuses to start
(CR-044, `AppConfig.resolve`). A production or beta target is refused too: rule 3; CR-049 is not approved.

**Installing:**
1. Allow installs from unknown sources for your file manager.
2. Open the APK.
3. It is signed with the debug key, so Play Protect may warn; that is expected for a DEV build.

**Signing in:**
* Use the synthetic DEV logins in `tests/hosted/DEV-TEST-LOGINS.md`, for example the reserved test phone with its
  fixed code. No SMS is sent.
* Use synthetic data only. Never enter real personal information: this is the DEV environment, not a beta.

**Calls and in-call games on your phone** need the DEV media server running on this computer
(`tests/hosted/livekit_dev.sh up`) and the phone on the same network. Stop it afterwards (`down`).

**What is intentionally off on DEV or for the beta** is listed in `Milestones/M11/M11H-Checkpoint.md` §5:
* production push delivery;
* production calling;
* Google Places production;
* age-assurance vendor;
* data-rights execution;
* Premium.

DEV is not a beta environment. No real participant may be onboarded with this build.
