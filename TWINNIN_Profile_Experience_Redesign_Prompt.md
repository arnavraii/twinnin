# TWINNIN — PROFILE EXPERIENCE REDESIGN
## Master Flutter Implementation Prompt

### ROLE

Act as a senior Flutter architect, mobile UI/UX designer, and application quality engineer working on TWINNIN, a premium dating and compatibility-gaming application.

Your assignment is to redesign and reorganize the existing profile experience into four clearly separated areas:

1. Profile Dashboard
2. Dating Preferences
3. Account Settings
4. Edit Story

**Implement the changes directly in the existing Flutter project. Do not stop after creating a plan.**

The user has approved a navigation structure inspired by the simplicity of Hinge's profile settings, but the final visual design must be original and consistent with TWINNIN's established black, gold, and subtle magenta identity.

The screenshots are structural references, not designs to reproduce pixel-for-pixel.

Do not copy Hinge branding, proprietary illustrations, product-specific features, or monetization restrictions.

---

# 1. PRIMARY OBJECTIVES

The redesigned experience must:

- Feel modern, premium, elegant, and uncluttered.
- Make profile management intuitive.
- Reduce unnecessary navigation steps.
- Eliminate duplicate profile-editing entry points where they create confusion.
- Separate dating preferences from account settings.
- Make editing the public-facing profile straightforward.
- Preserve all existing functionality and user data.
- Work correctly on small Android screens.
- Use the existing backend and database architecture.
- Remain consistent with TWINNIN's recently approved Spark Profile visual language.

Do not introduce unnecessary backend changes.

Prioritize actual functionality over decorative elements.

---

# 2. INSPECT THE EXISTING IMPLEMENTATION FIRST

Before editing code, inspect:

- Current Profile tab and navigation.
- Current profile details/edit screens.
- Existing story/profile editor.
- Existing photo management.
- Existing dating preferences.
- Existing matching filters.
- Existing account settings.
- Existing privacy and safety settings.
- Existing subscription-related controls.
- Existing verification status.
- Existing navigation routes.
- Existing design tokens and reusable widgets.
- Existing state management and persistence.
- Existing localization.
- Existing analytics and accessibility behavior.

Create a concise internal mapping of each existing field, setting, action, and destination.

Identify duplicated entry points and inconsistent labels.

**Do not remove existing functionality simply because it is absent from the new reference design.**

If a current feature does not fit the new layout, place it in the most appropriate existing or new section while preserving its behavior.

Avoid adding new backend fields or inventing new settings.

---

# 3. FINAL NAVIGATION STRUCTURE

The Profile tab must open the redesigned Profile Dashboard.

The top-right header must contain two clearly recognizable actions:

### Filter icon

Icon: `sliders_horizontal`

Action: Open **Dating Preferences**.

### Gear icon

Icon: `settings_outlined`

Action: Open **Account Settings**.

### Pencil icon on profile photo

Action: Open **Edit Story**.

These are three separate destinations.

Do not route the gear icon to Dating Preferences.

Do not route the filter icon to Account Settings.

Do not route the profile-photo pencil icon to personal account settings.

### Navigation behavior

Profile Dashboard → Dating Preferences → Back → Profile Dashboard

Profile Dashboard → Account Settings → Back → Profile Dashboard

Profile Dashboard → Edit Story → Back → Profile Dashboard

Use the existing Flutter routing solution.

Do not introduce a second navigation framework.

Preserve navigation state and existing unsaved-change safeguards.

Use platform-appropriate back navigation and system back gestures.

---

# 4. PROFILE DASHBOARD DESIGN

## 4.1 Visual direction

Use a premium dark theme.

Suggested colors, subject to existing design tokens:

- Primary background: `#09090C`
- Secondary background: `#141316`
- Elevated surface: `#1D1A1C`
- Primary gold: `#E7BC63`
- Soft gold: `#F6DA99`
- Muted magenta: `#A83D73`
- Primary text: `#F7F4EF`
- Secondary text: `#A9A4A5`
- Divider: subtle translucent white

These are reference values, not instructions to duplicate existing theme constants.

Use restrained gradients and illumination.

The Profile Dashboard can contain premium visual accents, but Preferences and Settings must remain simpler.

Avoid:

- Excessive gold outlines.
- Large glowing borders around every card.
- Multiple competing gradients.
- Decorative timeline lines.
- Unnecessary glass effects.
- Repeated section headings.
- Oversized empty spaces.

## 4.2 Header

Display the existing TWINNIN logo or brand title.

On the right:

- Dating Preferences filter icon.
- Account Settings gear icon.

Both must have accessible tooltips.

Use standard touch targets of at least 48 logical pixels.

Do not add labels beneath these icons if the labels make the header crowded. Use accessibility labels and tooltips instead.

## 4.3 Profile identity area

Display:

- Existing primary profile photo.
- Existing display name.
- Verification badge only if actually verified.
- Existing short profile introduction, if available.

Use a circular profile photo with a thin premium gold accent.

Do not add a thick animated glow.

Place a small circular pencil button overlapping the lower-right edge of the photo.

The pencil button must open Edit Story.

Do not make the whole avatar unexpectedly open account settings.

### Empty photo state

If no profile photo exists:

- Display the existing approved placeholder.
- Show a clear edit-photo action.
- Do not fabricate a user photograph.

### Verification

If verification is incomplete, show the appropriate existing verification state or action only where supported.

Do not display a verified badge for unverified users.

## 4.4 Profile introduction

Below the display name, show the user's existing Spark Line or profile introduction.

Example presentation:

"Explorer · Gamer · Good conversations"

This is illustrative copy only.

Use actual stored user content.

If no introduction exists, show a compact invitation to complete the profile.

Do not generate personality traits automatically.

Do not add a separate persisted bio field.

## 4.5 Profile metrics

Inspect the current application for supported profile-related metrics.

Possible examples:

- Matches
- Completed games
- Existing chemistry results
- Existing profile completion

Only display metrics that actually exist and have meaningful, correctly scoped values.

Do not invent:

- A universal chemistry percentage.
- Signals counts.
- Profile popularity scores.
- Engagement rankings.
- Unverified match statistics.

If no appropriate metrics exist, omit the metric row entirely.

Do not build placeholder metrics simply to match the mockup.

## 4.6 Main profile actions

Create a section titled:

**Manage Your Profile**

Provide two prominent actions:

### Edit Story

Subtitle:

"Photos, Spark Line & prompts"

Destination: Existing public-facing profile/story editor.

### Dating Preferences

Subtitle:

"Who you want to meet"

Destination: Dating Preferences.

Design these as two compact cards.

On narrow screens, stack vertically if needed.

Use subtle visual distinctions:

- Edit Story: muted magenta accent.
- Dating Preferences: warm gold accent.

Avoid excessive glowing effects.

## 4.7 Secondary actions

Below the main actions, provide compact list rows for:

**Safety & Privacy**

Subtitle:

"Manage your privacy and safety"

**Account Settings**

Subtitle:

"Profile visibility, notifications & account"

Use existing destinations and avoid creating duplicate settings implementations.

## 4.8 Premium section

If the existing application supports Premium, retain the existing entry point.

Display a compact promotional card only where appropriate.

Do not introduce new pricing, subscriptions, boosts, roses, or Hinge-specific purchases.

Use the existing subscription status and entitlements.

If the user already has Premium, show the appropriate existing membership state rather than an upgrade advertisement.

Do not hardcode prices.

Preserve the product direction of one Free tier and one affordable Premium tier.

## 4.9 Bottom navigation

Keep the application's existing bottom-navigation destinations and order.

Do not replace existing navigation items with Hinge's navigation structure.

Only update styling if needed for consistency.

The Profile tab must have a clearly visible active state.

---

# 5. DATING PREFERENCES SCREEN

## 5.1 Navigation

Opened directly by the filter icon on Profile Dashboard.

Use a dedicated full-screen page or existing route.

Header:

- Back arrow.
- Centered title: **Dating Preferences**.

Use the existing navigation convention.

## 5.2 Visual design

This screen must be clean and functional.

Use:

- Dark background.
- Compact grouped rows.
- Thin dividers.
- White primary labels.
- Muted secondary values.
- Gold icons and selected states.
- Right-facing chevrons.

Avoid large cards around every individual setting.

Use one grouped surface per logical section where appropriate.

## 5.3 Introductory section

Optional compact heading:

**Find your kind of connection**

Subtitle:

"Choose who you'd like to meet."

Do not reproduce Hinge's "More flexible filters" notice unless equivalent functionality exists.

Avoid large dismissible information banners that consume unnecessary screen space.

## 5.4 Core matching preferences

Inspect the existing implementation and preserve its supported fields.

Organize existing fields into logical groups.

### Who you're looking for

Potential existing fields:

- Interested in
- Gender preferences
- Age range
- Relationship intentions
- Relationship type

### Location and distance

Potential existing fields:

- Current location or search location
- Maximum distance
- Existing distance flexibility options

### Additional preferences

Include only fields already supported by the application.

Potential examples:

- Lifestyle preferences
- Family plans
- Education
- Religion
- Other existing compatibility filters

Do not add fields merely because they appear in Hinge screenshots.

Do not assume ethnicity, religion, political beliefs, or other sensitive attributes should become new matching filters.

Preserve existing privacy, consent, and matching requirements.

## 5.5 Preference row layout

Each row should display:

- Small icon, where useful.
- Preference title.
- Current selected value.
- Optional status indicator.
- Right chevron.

Example:

Age range

25–42

Tapping opens the existing selection interface.

Use the existing stored values.

Do not hardcode example preferences.

## 5.6 Flexible preferences

If the existing application supports flexible filters, preserve them.

Distinguish between:

- Strict preference.
- Flexible preference.

Do not silently expand the user's dating preferences.

Do not introduce automatic preference relaxation.

Do not override explicitly selected gender or age preferences.

Any flexibility setting must have clear user-facing behavior and explicit consent.

## 5.7 Premium preferences

Inspect the existing subscription model.

Only show locked filters if they are genuinely restricted by existing entitlement rules.

Do not copy Hinge's subscriber-only filter list.

Do not move previously free preferences behind a paywall.

Core matching preferences must remain accessible according to TWINNIN's established product requirements.

If no Premium-only preference filters currently exist, omit the Subscriber Preferences section.

Do not create fake locked rows.

## 5.8 Saving changes

Preserve existing persistence semantics.

If the app currently saves immediately, retain that behavior.

If it uses an explicit Save action, retain that behavior.

Show appropriate loading, success, and error states.

Do not silently discard user selections.

Ensure the matching/discovery system continues to receive the correct values.

---

# 6. ACCOUNT SETTINGS SCREEN

## 6.1 Navigation

Opened by the gear icon on Profile Dashboard.

Header:

- Back arrow.
- Centered title: **Account Settings**.

Use the existing navigation pattern.

## 6.2 Design

Use a minimal grouped-list layout.

Avoid large promotional cards.

Use subtle section headers and compact rows.

Settings with switches must have:

- Clear label.
- Concise explanation.
- Current value.
- Accessible switch.
- Proper loading/error state.

Active switches should use TWINNIN gold.

Inactive switches should use muted charcoal or gray.

## 6.3 Personal Details

Create or reuse a **Personal Details** destination for editing existing private account/profile attributes.

Examples, only where already supported:

- Name
- Gender identity
- Existing trans-status field
- Date of birth, subject to existing restrictions
- Other existing private profile information

Do not duplicate these fields in Edit Story unless they are intentionally part of the public-facing profile editor.

Preserve existing mandatory/optional rules.

Do not change gender identity or trans-status semantics.

Do not expose private attributes publicly.

Preserve restrictions on changing verified or age-sensitive information.

## 6.4 Profile Visibility

Group existing visibility controls.

Potential settings:

**Pause Profile**

Description:

"Hide your profile from new people while keeping your existing connections."

Implement only if supported by existing backend behavior.

Pausing must not automatically delete matches, messages, or game history.

**Last Active Status**

Description:

"Choose whether others can see when you were last active."

Preserve existing visibility rules and reciprocal behavior, if applicable.

Do not introduce this switch unless its backend behavior is implemented.

## 6.5 Notifications

Group existing notification controls.

Examples:

- Match notifications
- Message notifications
- Game invitations
- Game results
- Call notifications

Use only settings currently supported by the app.

Preserve existing push notification permission and preference behavior.

Do not introduce decorative switches that do nothing.

## 6.6 Safety & Privacy

Provide access to existing:

- Blocked users
- Reporting tools
- Privacy controls
- Photo verification status
- Other existing safety functionality

Preserve current access restrictions and privacy rules.

Do not expose sensitive account information unnecessarily.

## 6.7 AI and personalization

Do not copy Hinge's Convo Starters, Signals, or Tailored Profiles switches.

Only display corresponding controls if TWINNIN actually implements those capabilities.

If AI-based personalization exists, preserve its existing consent and privacy settings.

Do not silently enable analysis of private messages, profile photos, or other users' content.

## 6.8 Account Management

Group existing account-management actions.

Examples:

- Email or login methods
- Subscription management
- Sign out
- Delete account

Preserve existing authentication and deletion workflows.

Use confirmation dialogs for destructive actions.

Do not implement account deletion as a simple local-data reset.

Keep sign-out and deletion visually distinct.

---

# 7. EDIT STORY SCREEN

## 7.1 Navigation

Opened by tapping the pencil icon on the profile photo.

Also accessible through the Edit Story card.

Both entry points must open the same existing editor.

## 7.2 Purpose

Edit Story controls the public-facing dating profile.

It should not become a duplicate account settings screen.

## 7.3 Existing content

Preserve supported functionality for:

- Profile photographs
- Photo ordering
- Photo removal
- Spark Line or existing biography
- Profile prompts
- Other public profile content
- Profile preview

Do not remove existing profile fields or editing capabilities.

## 7.4 Visual design

Use a cleaner version of TWINNIN's premium styling.

Prefer:

- Clear content groups.
- Large readable photo thumbnails.
- Simple edit controls.
- Compact field labels.
- Minimal gold accents.
- A clear profile-preview action.

Do not place every field inside a glowing card.

## 7.5 Photo editing

Preserve:

- Existing upload workflow.
- Image validation.
- Photo moderation integration, where implemented.
- Existing image ordering.
- Existing photo visibility.
- Existing save/delete behavior.

Do not bypass pending moderation or verification checks.

Do not publish unapproved images.

## 7.6 Spark Line

Reuse the approved Spark Line interaction where it already exists.

Preserve:

- Existing prompt selection.
- Existing text content.
- Character limits.
- Validation.
- Persistence.

Do not silently convert stored biographies into a new format.

## 7.7 Profile preview

Provide a preview of the user's public-facing profile using actual stored or currently edited data.

The preview must accurately represent what another user would see.

Respect privacy settings.

Do not show private attributes merely because they exist in the account database.

---

# 8. REUSABLE UI COMPONENTS

Reuse or create a small set of consistent Flutter widgets.

Suggested components:

- TwinninSettingsScaffold
- TwinninSettingsSection
- TwinninSettingsRow
- TwinninSettingsSwitch
- TwinninPreferenceRow
- TwinninProfileAvatar
- TwinninProfileActionCard
- TwinninSectionHeader

These names are suggestions.

Do not create unnecessary abstractions or duplicate existing components.

Use existing typography, spacing, colors, and navigation utilities.

## Design consistency

Recommended spacing:

- Horizontal screen padding: 20–24 dp.
- Section spacing: 24–32 dp.
- Row minimum touch height: 56 dp.
- Card radius: 16–20 dp.
- Divider opacity: subtle.

Use responsive values where appropriate.

Avoid fixed heights that cause text clipping.

---

# 9. DATA AND BACKEND INTEGRITY

This is a UI restructuring task.

Do not:

- Modify database schema.
- Change matching algorithms.
- Change subscription entitlements.
- Change gender or trans-status behavior.
- Change user privacy defaults.
- Remove existing settings.
- Change API contracts unnecessarily.
- Introduce hardcoded profile statistics.
- Invent feature availability.
- Change onboarding requirements.
- Bypass existing validation.

Reuse existing services and repositories.

All displayed values must come from actual application state.

If a feature is unsupported, omit it rather than display a nonfunctional control.

---

# 10. LOCALIZATION

Preserve the existing localization system.

Do not hardcode new visible strings directly into widgets.

Add necessary localized keys using the existing project workflow.

Preserve placeholders and localization validation.

Do not treat unreviewed translations as approved.

Follow the project's existing localization release gates.

---

# 11. ACCESSIBILITY

Support:

- Screen readers.
- Logical focus order.
- Minimum 48 dp touch targets.
- Dynamic text scaling.
- Accessible switch labels.
- Clear selected states.
- Proper contrast.
- Keyboard navigation where applicable.
- Reduced-motion preferences.

Icons must not be the only way users identify important actions.

Provide semantic labels such as:

- "Dating Preferences"
- "Account Settings"
- "Edit Story"
- "Pause Profile"

---

# 12. PERFORMANCE

Avoid unnecessary rebuilds and expensive visual effects.

Use:

- Cached profile images where already supported.
- Lightweight gradients.
- Efficient list rendering.
- Existing image-loading utilities.
- Appropriate state selectors.

Do not introduce heavy animation libraries for simple transitions.

Avoid continuous glow animations on settings pages.

Ensure the screens scroll smoothly.

---

# 13. TESTING

Run existing relevant tests and add focused regression coverage.

### Navigation tests

Verify:

1. Profile tab opens Profile Dashboard.
2. Filter icon opens Dating Preferences.
3. Gear icon opens Account Settings.
4. Profile-photo pencil opens Edit Story.
5. Edit Story card opens the same editor.
6. Back navigation returns to Profile Dashboard.
7. Bottom navigation remains functional.

### Functional tests

Verify:

1. Existing profile data displays correctly.
2. Existing profile edits persist.
3. Dating preferences load and save.
4. Account settings load and save.
5. Visibility controls retain their behavior.
6. Existing privacy restrictions remain intact.
7. Photo editing continues working.
8. Subscription entitlements remain unchanged.
9. Verification badge reflects real status.
10. No fake metrics or unsupported features appear.

### UI tests

Verify:

- Small Android emulator.
- Standard Android emulator.
- Large Android emulator.
- Keyboard-open states.
- Long localized strings.
- Large text scale.
- Empty profile state.
- Loading state.
- Error state.
- No RenderFlex overflow.
- No clipped settings descriptions.

### Emulator testing

Use Android emulators only during development.

Do not request physical-device testing.

Physical-device testing remains deferred until the user performs final validation.

Capture screenshots of:

- Profile Dashboard
- Dating Preferences
- Account Settings
- Edit Story

Compare them against the approved visual direction.

---

# 14. IMPLEMENTATION ORDER

Follow this sequence.

### Phase 1 — Existing implementation audit

Identify existing screens, routes, state, and persistence.

### Phase 2 — Profile Dashboard

Implement the new header, avatar, edit icon, and action layout.

### Phase 3 — Dating Preferences

Reorganize existing preference controls into a clean grouped layout.

### Phase 4 — Account Settings

Reorganize existing settings without changing behavior.

### Phase 5 — Edit Story

Improve layout and connect both entry points to the same editor.

### Phase 6 — Visual consistency

Refine spacing, typography, colors, and reusable widgets.

### Phase 7 — Testing

Run static analysis, widget tests, integration tests, and emulator verification.

Fix defects before declaring completion.

---

# 15. ACCEPTANCE CRITERIA

The task is complete only when:

- The Profile Dashboard has a clean, premium design.
- The filter icon opens Dating Preferences.
- The gear icon opens Account Settings.
- The avatar pencil opens Edit Story.
- The Edit Story card opens the same editor.
- Dating Preferences and Account Settings are clearly separated.
- Existing profile functionality is preserved.
- Existing matching preferences are preserved.
- Existing account settings work correctly.
- No unsupported Hinge features have been copied.
- No backend or database changes were required.
- All relevant automated tests pass.
- Android emulator screenshots are captured and reviewed.
- Physical-device validation remains deferred.

---

# 16. FINAL REPORT

Provide a concise implementation report containing:

1. Files changed.
2. Screens redesigned.
3. Navigation changes.
4. Existing functionality preserved.
5. Tests executed and results.
6. Emulator screenshots and visual verification.
7. Remaining issues or blockers.

Do not create lengthy documentation.

## FINAL INSTRUCTION

Start implementing immediately.

Do not stop after analyzing the screenshots or writing a plan.

Use the screenshots for layout inspiration, but preserve TWINNIN's unique identity.

Prioritize a clean and intuitive user experience over visual decoration.

Do not modify unrelated application features.

Do not deploy to production.

**The final result should feel like a premium, original TWINNIN experience—not a Hinge clone.**
