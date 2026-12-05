# TWINNIN — Chemistry Stories, Discover, Onboarding & Secret Spark

**Implementation brief for Claude | Status: Approved product direction; implementation pending**  
**Target: DEV only | Platform for interim testing: Android emulator only**

> **Claude: implement the complete scope below, not just a design proposal.** Inspect the existing Flutter, Supabase/PostgreSQL, storage, matching, game, moderation, and onboarding implementations first. Reuse established components, security controls, and data contracts. Continue through implementation without routine approval requests. Deliver a tested DEV implementation, screenshots, and a concise report of changes, tests, and remaining blockers. Do not claim anything passed unless it was actually run.

## 1. Non-negotiable project constraints

- **Focus on finishing usable app functionality and the Discover/onboarding UI.** Do not expand into unrelated features.
- Work **only in DEV** using synthetic test accounts and synthetic/appropriately licensed test images. Do not create beta/production environments, real participants, billing, or production integrations.
- **Android emulator only** for interim validation. Do not request, connect, or test a physical phone. The product owner will personally test physical devices when the project is finished. iOS validation remains deferred until available.
- Preserve existing server-side jurisdiction, registration, age-assurance, consent, privacy, matching, safety, and moderation gates. A polished UI must never bypass them.
- Keep independent penetration testing and monetization implementation deferred until the app's core functionality is complete. Do not weaken baseline security or privacy safeguards.
- Do not edit existing game prompts, question/answer fixture content, or approved profile-question wording. Product owner will manually redesign game content later.
- **English product text for the 12 profile questions is approved.** French drafts are **not** approved and stay pending for the final editorial/localization review. Preserve localization plumbing and layout compatibility; do not hold up DEV functionality for French approval.
- Preserve the existing black, metallic-gold, and crystal-heart TWINNIN visual language. Make the UX original rather than a direct Hinge clone.
- Respect existing change-request and migration/documentation conventions. Record material changes as required by project governance, without repeatedly stopping for routine approval. Surface genuine security, privacy, or irreversible blockers explicitly rather than silently bypassing them.

## 2. Finalized English profile-question library (12/12 approved)

Mark **these exact English strings** as product-owner approved. Retain the associated French drafts in the pending localization ledger; do not mark them linguistically or editorially approved.

| # | Approved English question | Existing fr-CA draft — pending |
|---|---|---|
| 1 | My ideal Sunday looks like | Mon dimanche idéal ressemble à |
| 2 | Ask me about | Posez-moi des questions sur |
| 3 | A game I'd beat you at | Un jeu où je vous battrais |
| 4 | A green flag I look for | Un signe positif que je recherche |
| 5 | A small thing that makes my day | Une petite chose qui illumine ma journée |
| 6 | The best trip I've taken | Le plus beau voyage que j'ai fait |
| 7 | Something I'm learning right now | Ce que j'apprends en ce moment |
| 8 | My go-to order | Ma commande habituelle |
| 9 | My most harmless hot take | Mon opinion tranchée la plus inoffensive |
| 10 | A first date I'd love | Un premier rendez-vous qui me plairait |
| 11 | A show I'll always rewatch | Une série que je revois toujours |
| 12 | This weekend you'll find me | Ce week-end, vous me trouverez |

Requirements:

- Make all 12 questions available in the profile picker, in the listed order.
- Allow users to select multiple **distinct** questions and write their own answers.
- Allow editing, replacing the selected question, reordering, and removing answers without corrupting other selections.
- Show approved, visible answers naturally between photos in Discover.
- Recommend **4 photos + 3 answered questions**, but **do not introduce a new mandatory minimum** or change existing eligibility rules without an explicit approved requirement.
- Preserve existing per-field visibility, safety, and privacy controls. No fake answers or fabricated profile fields.

## 3. Chemistry Stories — Discover profile presentation

### 3.1 Canonical story sequence

Build a **single continuous vertical scroll** for one profile, in this default order:

1. **Hero photo (Photo 1)** — name, age, approximate location, interest tags, and a verified badge only if actually verified.
2. **Question 1 + answer** — first personality moment.
3. **Photo 2** — another side of the person.
4. **Question 2 + answer**.
5. **Question 3 + answer**.
6. **Photo 3**.
7. **Photo 4**.
8. **Chemistry invitation** — distinctive invitation to express interest and eventually play an existing game.

The user controls which eligible photos fill Photo 1–4 and which answered questions fill Question 1–3. **Reordering photos changes photo-slot order; reordering answers changes question-slot order.** It does not arbitrarily scramble the interleaving pattern. Support additional optional photos and prompts gracefully using an explicit extension rule; do not let them produce a run of unbroken text cards or disrupt the core sequence.

If content is absent or not eligible for public display, **skip its slot and reflow**. Never render an enormous grey placeholder or reveal a pending/rejected image. If the entire profile is ineligible for Discover under existing rules, honor that server decision.

### 3.2 Original TWINNIN identity

- **Chemistry Chapters:** `First Impression`, `Beyond the Photo`, `Let's Connect` as subtle section markers; a restrained metallic-gold reading/progress indicator may show movement through the story.
- **Spark Moments:** replace repetitive Hinge-style hearts with a recognizable, accessible **Spark** interaction on eligible photo or answer moments. It records interest in the existing matching system, optionally referencing the originating item without leaking private data.
- **Chemistry Invitation:** a visually distinctive game-themed section at the end of the story. Avoid repeated oversized `Invite to play` CTAs at the top, bottom, and within the content. Keep one compact, discoverable persistent action if needed.
- Large portrait images; varied but consistent prompt-card layouts; premium typography; thoughtful spacing; subtle lightweight motion; reduced-motion support; adequate contrast and touch targets.
- Compact filters, clear skip/next-profile behavior, predictable back navigation, scroll-position handling, and image prefetch/lazy loading.
- Do not obscure faces, prompts, or navigation with floating controls or bottom bars.
- Do not invent compatibility percentages, activity status, verification badges, or precise location.

### 3.3 Matching and chat must remain gated

Preserve the approved interaction sequence:

**Mutual interest → Play a game → Both privately choose Keep Talking → Chat unlocks.**

A Spark is an **expression of interest**, not a chat unlock, game bypass, or entitlement to another person's content. Reuse existing matching/game APIs and server authorization. Ensure repeated taps do not create duplicate matches or sessions. If the current `Invite to play` control bypasses mutual-interest rules, correct the wiring without weakening the server gates. Preserve reporting, blocking, unmatching, age eligibility, and jurisdiction rules.

## 4. Build Your Story — onboarding and profile editing

Integrate a guided **Build Your Story** step into the existing profile setup **after** the required account, jurisdiction, age, and consent checks. Do not reorder or bypass those checks.

Users must be able to:

1. Add, replace, remove, and reorder eligible public profile photos.
2. Pick from the 12 approved questions and write/edit answers.
3. Reorder selected questions independently of photos.
4. See the canonical interleaved story order in a clear editor (drag handles or accessible move-up/move-down controls).
5. Preview their Discover story before finishing, with clear indications when an image is pending or not publicly visible.
6. Save, leave, return, and resume without losing edits.
7. Reopen the editor at **You → Edit Profile → Edit Story**.
8. Keep the optional private Secret Spark slot separate from public story photos.

Persist ordered photo references, question identifiers, answers, and visibility information **server-side** with existing authorization/RLS conventions. Use stable identifiers and explicit ordering; validate ownership, duplicates, deletion/replacement, and stale concurrent edits. Avoid silently changing other fields or introducing new mandatory completion gates.

## 5. Secret Spark — optional private photo

### 5.1 Purpose and UX

Add **one optional private, flirty but non-explicit photo** called **Secret Spark**. This is a distinct feature, **not** an extra public photo in the canonical story sequence.

- Owner adds/replaces/deletes it in Build Your Story or Edit Profile.
- In Discover, eligible viewers may see an **elegant locked Secret Spark teaser**; show **no actual photo, thumbnail, blurred photo, color-derived preview, or metadata that reveals the image**.
- Matching, game participation, and chat remain fully usable without uploading, requesting, or sharing Secret Spark.
- After **chat is unlocked** through the existing mutual Keep Talking flow, the owner may **explicitly grant access to that individual match**.
- Sharing is **off by default**, per-match, revocable, and never automatically triggered by a match, game, purchase, or subscription.
- Allow the owner to see exactly which matches currently have access and to withdraw each grant.
- On block, unmatch, account deletion, photo deletion/replacement, or explicit revocation, deny future access; do not inherit grants when replacing an image.
- Use neutral, non-coercive copy. Never promise screenshot-proof or completely uncopyable media.

### 5.2 Safety and moderation

- Secret Spark must follow the **existing non-explicit photo policy**: no nudity or sexual activity. Do not expand the content policy to explicit imagery.
- Reuse PhotoGuard as the on-device **advisory** pre-upload check and existing server-side moderation. **A device-side score is not trusted approval.**
- **Only server-approved private images can be revealed** to an authorized match. The owner may see their own pending/rejected status in the editor.
- Do not auto-approve or silently bypass human review as part of this scope. Do not introduce a new hosted AI service or separate PhotoGuard server.
- Do not transmit, log, or store PhotoGuard scores unless an existing approved requirement explicitly permits it.

### 5.3 Server-enforced private-media authorization

- Store private images in a private storage location distinct from public profile media, with least-privilege server authorization and per-object ownership checks.
- **Never** rely on hiding a Flutter widget, a predictable path, a client-side flag, or knowledge of an object ID to protect the photo.
- Every private-media read must verify: requester identity, existing eligible mutual relationship, completed chat unlock, explicit active owner grant for **this** match and **this** image version, approved moderation state, and absence of block/unmatch/revocation/deletion.
- Prefer an authorization-checked media delivery path that can enforce revocation for subsequent requests. If using expiring signed URLs, acknowledge and minimize the window during which an already-issued URL may remain usable; do not claim instantaneous revocation of cached/downloaded copies.
- Keep private photos out of push notifications, analytics, logs, public thumbnails, and unauthenticated URLs. Avoid accidental caching or persistence beyond the minimum necessary.
- Document realistic screenshot deterrence limits; do not claim that screenshots or external-camera captures are impossible.
- Preserve existing privacy classifications, data-retention controls, deletion workflows, audit practices, and safety reporting.

## 6. Visual acceptance criteria

- Consistent TWINNIN dark/metallic-gold typography, spacing, icons, cards, and crystal-heart identity.
- Story is clearly different from Hinge: **chapters, Spark Moments, and game-led connection**, not a clone of a white-card feed with hearts on everything.
- Four-photo/three-answer profile renders in the precise order from §3.1.
- Images fill their frames cleanly with sensible cropping; no stretching, huge empty placeholders, or clipped faces caused by controls.
- Text is readable; long answers wrap; controls do not overlap content, status bar, gesture navigation, or bottom navigation.
- Layout works on at least two Android emulator viewport sizes and with larger text settings; support English/French layout without requiring French editorial approval now.
- Secret Spark's locked state is unmistakably private and shows no image-derived visual content.
- Empty, loading, error, pending-review, rejected, revoked, blocked, and no-more-profiles states have deliberate UI rather than silent failure.
- Motion is restrained, performant, and respects reduced-motion settings.

## 7. Implementation plan — execute in order

1. **Inspect:** map existing Discover, onboarding, You/Edit Profile, photo moderation, storage, question picker, matching, game, and chat-unlock flows. Identify reusable APIs/components and actual gaps.
2. **Approve English strings:** record the exact 12 questions as approved, French still pending.
3. **Story data model:** introduce minimal authorized server-side ordering and answers persistence only where needed; follow migration/change-request conventions.
4. **Story builder:** implement photo slots, prompt selection, editing, ordering, preview, save/resume, and You → Edit Profile → Edit Story.
5. **Discover:** implement canonical interleaving, chapter design, Spark action, game invitation, responsive layouts, and graceful missing-content states.
6. **Secret Spark:** add separate private storage, moderation, per-match grants/revocation, owner controls, locked teaser, and authorized viewing after chat unlock.
7. **Integrate:** preserve and verify matching → game → mutual Keep Talking → chat gating and safety/privacy controls.
8. **Validate on Android emulators only**, resolve defects, update relevant docs and checkpoint, and provide screenshots and a DEV build if the project workflow supports it.

Do not introduce unrelated content-polish, French-approval, monetization, independent pen-test, physical-device, or iOS work during this implementation.

## 8. Completion checks — evidence required

Use synthetic accounts and images. Report each as **PASS / FAIL / NOT RUN**, with actual evidence rather than assumptions.

- [ ] All 12 approved English questions appear in the picker; French status remains pending.
- [ ] User can select multiple distinct prompts, answer, edit, replace, reorder, and remove them.
- [ ] User can upload, replace, remove, and reorder photos; order persists after app restart and sign-in.
- [ ] Preview and public Discover show **Photo 1 → Q1 → Photo 2 → Q2 → Q3 → Photo 3 → Photo 4 → Game invitation** when all content is eligible.
- [ ] Fewer eligible photos/prompts render without gaps, giant placeholders, or unapproved-photo leaks.
- [ ] Spark uses existing matching and does not directly unlock chat.
- [ ] Mutual interest → game → both Keep Talking → chat unlock works; declining/blocked/unmatched paths remain protected.
- [ ] Secret Spark is optional, separate from public photos, and locked by default.
- [ ] Unauthorized, unmatched, blocked, revoked, and pre-chat-unlock requests cannot fetch Secret Spark media, including direct object/API requests.
- [ ] Explicit per-match grant works only for an approved image; revocation and replacement invalidate future authorized access as designed.
- [ ] Pending/rejected Secret Spark images cannot be revealed; PhotoGuard cannot authorize media on its own.
- [ ] No secret/private image content appears in notifications, logs, analytics, public thumbnails, or unauthenticated links.
- [ ] Responsive Android emulator screenshots show no clipped content, overlapping controls, or broken scrolling.
- [ ] Existing relevant automated tests and CI gates are run where practical; failures are fixed or documented accurately.

**Final handoff:** provide (a) files/components and migrations changed, (b) a compact test-results table, (c) screenshots of full Discover scroll, story builder, preview, locked Secret Spark and authorized reveal, (d) any unresolved blockers, and (e) exact DEV build path if produced. **Do not report physical-device or iOS testing as passed.**

---

**Definition of done:** Chemistry Stories is usable end-to-end on DEV with the approved English prompts, interleaved photos and answers, a persistent story editor, the existing game-gated chat journey, and a secure opt-in Secret Spark private reveal. No beta/production activation, billing, or real users.
