# TWINNIN — Chemistry Theatre UI/UX Design Specification

**Status:** Approved visual direction; implementation required  
**Audience:** Claude working in the existing TWINNIN Flutter repository  
**Purpose:** Redesign TWINNIN as a distinctive, premium, game-first connection app that does **not** look like a conventional dating app.

---

## 0. Core instruction to Claude

Read this file before modifying the UI.

Implement the redesign directly in the existing Flutter application, page by page, using the current navigation, state management, backend APIs, privacy rules, safety controls, and existing product functionality.

Do **not** recreate the app from scratch.

Proceed through the screens continuously without pausing for routine visual approval. The product owner will review the completed redesign after implementation.

### Primary objective

TWINNIN should feel like an interactive visual story where two people gradually discover each other, play together, and decide whether to continue.

The defining experience is:

> **Discover someone → Explore their story → Spark → Match → Play together → Discover chemistry → Both choose Keep Talking → Unlock free chat**

### Brand promise

> **Less Swiping. More Sparking.**

---

# 1. Design concept — Chemistry Theatre

TWINNIN should not use the standard dating-app formula of white cards, stacked profiles, repeated heart buttons, and swipe-first interactions.

The app should feel like entering a shared stage or story.

## 1.1 Visual identity

- Obsidian black and charcoal as the structural foundation.
- Metallic gold and champagne for primary actions and meaningful emphasis.
- Deep burgundy/rose and muted teal light ribbons to represent two people approaching each other.
- Crystal-heart symbolism used sparingly.
- Cinematic photography.
- Editorial layouts rather than repeated generic cards.
- Elegant serif headings paired with readable sans-serif controls and body text.
- Smooth, restrained motion.
- Minimal clutter.
- One obvious primary action per screen.

## 1.2 Emotional tone

The app should feel:

- Mature
- Romantic
- Curious
- Playful
- Safe
- Premium
- Personal
- Easy to understand

It must not feel:

- Like a casino
- Like a generic dating clone
- Overly sexual
- Overly dark or intimidating
- Visually noisy
- Paywall-first
- Like a copied Hinge, Bumble, Tinder, or PURE interface

---

# 2. Shared visual system

Use existing centralized Flutter theme tokens and Narrate-inspired components wherever they already exist. Avoid scattered hardcoded colors.

## 2.1 Suggested palette

| Token | Reference | Use |
|---|---:|---|
| Obsidian | `#070708` | Main background |
| Charcoal | `#151517` | Cards and panels |
| Elevated charcoal | `#202023` | Inputs, sheets, selected surfaces |
| Deep bronze | `#8C6400` | Gradient depth and border shadows |
| Metallic gold | `#D4A017` | Primary CTA, selected states |
| Bright gold | `#F0C94A` | Active emphasis and progress |
| Champagne | `#F5E5AE` | Soft highlight and secondary accents |
| Rose energy | `#7D164A` / `#B42A68` | One-person energy ribbon |
| Teal energy | `#0D6971` / `#18A0A3` | Other-person energy ribbon |
| Primary text | `#F8F5EE` | Headlines and body |
| Secondary text | `#B9B1A3` | Supporting copy |
| Muted text | `#7D776D` | Inactive labels |
| Destructive | Existing safety red | Only true destructive/error states |

Gold is an accent, not the default color for all text and borders.

## 2.2 Typography

- Major story headings: elegant editorial serif.
- Controls, labels, body text: clean sans-serif.
- Avoid using serif for long body paragraphs.
- Keep a clear hierarchy between:
  - Page title
  - Chapter title
  - Prompt label
  - Prompt answer
  - Helper text
  - CTA label

## 2.3 Shared components

Create or reuse consistent Flutter primitives:

- `TwinninPageScaffold`
- `TwinninBackButton`
- `TwinninPrimaryButton`
- `TwinninSecondaryButton`
- `TwinninEditorialHeading`
- `TwinninSectionLabel`
- `TwinninGoldProgressLine`
- `TwinninStoryChapter`
- `TwinninPhotoFrame`
- `TwinninSparkButton`
- `TwinninDarkBottomSheet`
- `TwinninDropdownField`
- `TwinninSettingsRow`
- `TwinninStatusBadge`
- `TwinninEmptyState`
- `TwinninErrorState`

## 2.4 Background architecture

Every screen must separate:

1. Background visual layer
2. Optional readability overlay
3. Native Flutter foreground UI

Never bake text, buttons, logos, or controls into background artwork.

Background artwork should be replaceable without rebuilding layout logic.

## 2.5 Usability guardrails

- Respect safe areas.
- Minimum accessible touch targets.
- No controls hidden behind bottom navigation or keyboard.
- No text clipping or RenderFlex overflow.
- Preserve scroll position where expected.
- Avoid excessive parallax.
- Respect reduced-motion preferences.
- Do not let originality reduce clarity.
- Maintain obvious Back, Continue, Save, Close, and Cancel behavior.

---

# 3. Global product rules to preserve

Unless a screen-specific requirement explicitly says otherwise, preserve:

- Existing authentication
- Existing jurisdiction-first registration order
- Age assurance
- Invitation-only controls
- Matching and eligibility rules
- Game engine
- Chemistry result logic
- Mutual Keep Talking decision
- Chat unlock rules
- Reporting and blocking
- Account restrictions
- Safety resources
- Photo privacy and storage controls
- Secret Spark authorization
- Existing localization structure

Do not modify game prompt wording during this redesign.

Do not activate monetization, production services, or real-user beta.

Use Android emulator testing during development. Physical-device testing remains deferred to the product owner.

---

# 4. Page-by-page design specification

---

## Page 1 — Welcome / Landing

### Concept

**Two paths about to meet.**

### Background

- Deep obsidian black.
- Rose ribbon enters from one side.
- Teal ribbon enters from the other.
- They nearly meet behind the logo placeholder.
- Fine metallic-gold highlights.
- No people or profile photographs.

### Foreground

- Small `18+` indicator at top-right.
- Official TWINNIN logo placeholder.
- TWINNIN wordmark.
- Tagline: **Less Swiping. More Sparking.**
- Supporting copy: **Meet through games, discover your chemistry, and connect when it feels right.**
- Primary CTA: **Create an account**
- Secondary CTA: **I already have an account**
- Terms and Privacy links.

### Preserve

- Existing sign-up routing.
- Existing sign-in routing.
- Existing authenticated-session restoration.

---

## Page 2 — Country and Province/State

### Concept

**Where your story begins.**

### Background

- Charcoal black.
- Very subtle abstract contour lines inspired by maps.
- No real maps, GPS markers, or precise-location imagery.

### Foreground

- Back button.
- Small label: **Before we begin**
- Heading: **Where do you live?**
- Existing approved explanation.
- Country dropdown:
  - Canada
  - United States
- Dependent Province/Territory or State dropdown.
- Gold Continue button.

### Behavior

- Changing country clears incompatible region selection.
- Preserve jurisdiction-first account flow.
- Preserve server checks.
- No automatic GPS/IP inference.

---

## Page 3 — Authentication Methods

### Concept

**Choose your way in.**

### Background

- Near-black.
- Narrow vertical opening of light at the centre.
- Subtle rose and teal reflections at edges.

### Foreground

- Back button.
- Compact logo placeholder.
- Heading: **Start your story.**
- Supporting line: **Choose a secure way to continue.**
- Existing auth methods only.
- Use elegant horizontal rows instead of identical oversized pills.

### Preserve

- Google, Apple, phone, and quick-sign-in behavior where currently supported.

---

## Page 4 — Phone Number

### Concept

**A private key into TWINNIN.**

### Background

- Obsidian.
- Subtle enlarged crystal facet.
- Soft gold edge lighting.

### Foreground

- Back button.
- Heading: **What’s your phone number?**
- Existing privacy explanation.
- Unified phone field with country code and number.
- Lock icon and verification note.
- Gold Continue button above keyboard.

### Preserve

- Formatting
- Validation
- OTP flow
- Country code selector

---

## Page 5 — OTP Verification

### Concept

**Complete the connection.**

### Background

- Six faint gold points connected by a subtle line.
- Each point illuminates as a digit is entered.

### Foreground

- Back button.
- Heading: **Check your phone.**
- Masked number.
- Six OTP cells.
- Resend timer.
- Verify action.
- Privacy helper text.

### Preserve

- OTP timing
- Resend behavior
- Errors
- Retry logic

---

## Page 6 — Age Eligibility

### Concept

**Before the story begins.**

### Background

- Black-to-charcoal gradient.
- Subtle gold protective arc.

### Foreground

- Back button.
- Heading: **When’s your birthday?**
- Existing adults-only explanation.
- Date input.
- Compact 18+ explanation.
- Gold Continue button.

### Preserve

- Jurisdiction-specific age policy.
- Age-assurance architecture.
- Do not imply DOB alone completes age assurance.

---

## Page 7 — Build Your Story Overview

### Concept

**You are creating a story, not completing a form.**

### Background

- Obsidian canvas.
- Thin metallic-gold vertical trail.
- Three stops:
  1. First Impression
  2. Beyond the Photo
  3. Let’s Connect

### Foreground

- Heading: **Build your story.**
- Explanation of alternating photos and prompts.
- Three editorial sections:
  - Your Scenes
  - Your Moments
  - Your Preview
- Real progress summary.
- CTA: **Start building**

---

## Page 8 — Your Scenes / My Photos

### Concept

**Arrange the moments people discover.**

### Background

- Plain obsidian.
- Very faint film-strip texture.

### Foreground

- Back button.
- Heading: **Your Scenes**
- Public photo counter.
- Six portrait photo slots.
- First slot marked **Opening scene**.
- Empty slots: **Add scene**.
- Occupied photo actions:
  - View
  - Replace
  - Remove
  - Set as opening scene
  - Reorder
- Separate Secret Spark section.
- CTA: **Continue building**

### Status behavior

Do not show routine manual-review labels if routine manual review is no longer part of the approved flow.

Only show status when a photo is genuinely held, unavailable, or rejected.

---

## Page 9 — Choose Your Moments / Prompt Picker

### Concept

**Give people something worth asking about.**

### Background

- Dark charcoal.
- Very subtle low-contrast quotation marks.

### Foreground

- Heading: **Choose your moments.**
- Display all 12 approved prompts.
- Editorial tiles rather than plain settings rows.
- Selected prompts get gold edge and story order number.
- Support answer entry, edit, remove, and reorder.
- CTA: **Add to my story**

### Preserve

Use the approved English wording exactly.

---

## Page 10 — Unified Edit Your Story

### Concept

**One place to shape how people discover you.**

### Header

- Back button.
- Title: **Edit your story**
- Done action.
- Real completion indicator.
- Tabs:
  - Build
  - Preview

### Build sections

1. Your Scenes
2. Your Moments
3. About You
4. What You’re Looking For
5. Secret Spark
6. Story Order

Do not turn this into one endless generic settings form.

Use expandable editorial sections and concise summaries.

### Preview tab

Render the actual public Chemistry Story.

---

## Page 11 — Discover Cover

### Concept

**Open someone’s story.**

### Background

- Full-bleed hero photograph.
- Subtle bottom gradient.
- Very faint rose and teal framing light.

### Foreground

- Discover header.
- Filters action.
- Chapter marker: `01 / 03 — First Impression`
- Public display name and age.
- Approximate location.
- Maximum three interests initially.
- Expand option for more interests.
- Primary CTA: **Open Story**
- Secondary actions:
  - Pass
  - Spark

No stacked-card swipe UI.

---

## Page 12 — Public Chemistry Story

### Concept

**A profile unfolds as a journey.**

### Sequence

1. Hero photo
2. Profile question 1
3. Photo 2
4. Profile question 2
5. Profile question 3
6. Photos 3 and 4
7. Final prompt or short summary
8. Photos 5 and 6
9. Secret Spark card
10. Chemistry Invitation

### Chapters

- `01 / 03 — First Impression`
- `02 / 03 — Beyond the Photo`
- `03 / 03 — Let’s Connect`

### Chemistry Trail

- Thin gold line progresses as user scrolls.
- Small crystal marker moves through chapters.

### Variation

- Prompt 1 as oversized editorial quote.
- Prompt 2 with gold vertical accent.
- Prompt 3 paired with photography.
- Photos 3 and 4 may use a two-frame cinematic composition.

Avoid repeating identical rounded cards.

---

## Page 13 — Spark Interaction

### Concept

**This moment caught my attention.**

### Bottom sheet

- Small preview of selected photo or answer.
- Heading: **Send a Spark?**
- Explain that Spark expresses interest but does not unlock chat.
- Optional short comment only if currently supported.
- CTA: **Send Spark**
- Cancel.

Use dark translucent surface and thin gold edge.

No Hinge-style heart icon treatment.

---

## Page 14 — Mutual Spark / Match

### Concept

**Two paths meet.**

### Background

- Rose ribbon and teal ribbon meet at centre.
- Subtle crystal-heart form.
- Two profile photographs in separate soft-edged frames.

### Foreground

- TWINNIN label.
- Heading: **You both sparked.**
- Supporting line: **Now discover how you connect.**
- CTA: **Choose your first game**
- Secondary: **Not now**

Chat does not unlock here.

---

## Page 15 — Play Hub / The Stage

### Concept

**Shared experiences, not mini-game tiles.**

### Background

- Dark stage-like foundation.
- Rose light from one side.
- Teal light from the other.

### Sections

- Game Now
- Continue Playing
- Choose a Game
- Recent Chemistry

Render game choices like theatre tickets or story scenes.

Preserve all existing game titles and logic.

---

## Page 16 — Active Game / Duo Stage

### Concept

**Two people, one shared stage.**

### Background

- One participant’s colour on the left.
- Other participant’s colour on the right.
- Gold emerges in the centre when both answer.

### Foreground

- Participant avatars opposite each other.
- Central question.
- Answer choices clearly arranged.
- Locked-in state.
- Reveal action only when allowed.
- Compact safety menu.
- Existing call controls accessible during in-call games.

---

## Page 17 — Chemistry Reveal

### Concept

**Show shared moments, not fake compatibility scores.**

### Background

- Rose and teal ribbons overlap into gold patterns.

### Content

- Shared answers.
- Differences.
- Conversation themes.
- No fabricated percentage.

### Actions

- Keep Talking
- Play Another
- Leave respectfully

Keep Talking remains private until mutual.

---

## Page 18 — Connections / Your Constellations

### Concept

**Connections appear as relationships between two points.**

### Row design

- Two small profile circles joined by subtle line.
- Real state shown through line treatment:
  - Invited
  - Playing
  - Awaiting decision
  - Chat unlocked
  - Unavailable
- Name.
- Active game or latest message preview.
- Timestamp where relevant.

Keep the overall layout easy to scan like a simple list.

---

## Page 19 — Chat

### Concept

**The story continues in conversation.**

### Background

- Dark charcoal.
- Extremely subtle intertwined linework.
- No texture behind actual message content.

### Header

- Two small profile images.
- Connection name.
- Real state.
- Call and menu actions.

### Messages

- Incoming: charcoal.
- Outgoing: restrained metallic-gold gradient.
- High contrast.

### Compact actions

- Call
- Play Again
- Plan a Date

Secret Spark sharing appears only when eligible.

---

## Page 20 — Secret Spark

### Concept

**A private sealed invitation, not a public tease.**

### Public card

- Lock/crystal icon.
- Heading: **A little more, shared by choice.**
- No blurred image.
- Explain that the owner may share after chat unlocks.

### Owner controls

- Add
- Replace
- Remove
- See connections with access
- Revoke per connection

### Recipient view

- Sealed before sharing.
- Private full-screen viewer after explicit sharing.
- Report and Close actions.

Never expose through thumbnails, notifications, analytics, or public URLs.

---

## Page 21 — You Dashboard

### Concept

**A personal control room, not a settings dump.**

### Header

- Profile photo.
- Public display name.
- Real story completion.
- Edit Story.
- Preview Story.

### Main areas

#### My Story
- Scenes
- Moments
- Preferences
- Secret Spark

#### Safety & Privacy
- Verification status
- Blocked accounts
- Privacy and data rights
- Safety Centre

#### Account
- Language
- Region
- Notifications
- Help
- Sign out

Avoid Hinge-style “Get More / Safety / My App” tab duplication.

---

## Page 22 — Safety Centre

### Concept

**Calm, clear, and trustworthy.**

### Visual rules

- Black-to-charcoal.
- Muted champagne icons.
- No romantic ribbons.
- Red only for genuine urgent/destructive state.

### Sections

- Report or Block
- Blocked Accounts
- Safe Dating
- Date Check-In
- Trusted Contact
- Restrictions and Appeals
- Crisis Resources
- Privacy and Data Requests
- Help & Support

Safety must remain accessible and free.

---

## Page 23 — Help & Guides

### Concept

**An editorial knowledge library.**

### Categories

- Getting Started
- Build Your Story
- Playing Together
- Chemistry and Matching
- Chat and Calls
- Photos and Privacy
- Safe Dating
- Account Management

Use large topic cards and gold line icons.

Do not invent legal or policy content.

---

# 5. Foreground and background asset guidelines

## 5.1 Foreground

Foreground UI must remain native Flutter:

- Text
- Buttons
- Icons
- Tabs
- Inputs
- Menus
- Sheets
- Navigation
- Status labels

## 5.2 Backgrounds

Backgrounds may include:

- Abstract light ribbons
- Crystal facets
- Stage lighting
- Soft contour lines
- Subtle gold trails
- Dark gradients

Backgrounds must not include:

- User-visible text
- Buttons
- Logos
- Profile names
- Fake data
- Embedded controls

## 5.3 Photography

- Use real approved profile photos from app data.
- Preserve aspect ratio.
- Avoid aggressive face-cropping.
- Do not obscure faces with text or controls.
- Use tasteful gradient overlays only when needed.

---

# 6. Animation and motion

Use subtle motion only:

- Chapter fade-in
- Gold trail progress
- Ribbon convergence on match
- Gentle card elevation
- Answer lock-in transition
- Chemistry reveal transition

Do not use:

- Constant pulsing
- Excessive particles
- Flashing effects
- Heavy parallax
- Long blocking animations

Respect reduced motion.

---

# 7. Implementation order

Implement in this order:

1. Shared theme and components
2. Welcome
3. Country/region
4. Authentication
5. Phone/OTP
6. Age eligibility
7. Build Your Story overview
8. Your Scenes
9. Choose Your Moments
10. Unified editor
11. Discover cover
12. Public Chemistry Story
13. Spark
14. Mutual Spark
15. Play Hub
16. Active game
17. Chemistry reveal
18. Connections
19. Chat
20. Secret Spark
21. You Dashboard
22. Safety Centre
23. Help & Guides
24. Final visual consistency pass

Do not stop for routine visual approvals.

---

# 8. Final visual QA

Review the finished interface as one product.

Verify:

- All screens follow Chemistry Theatre.
- Rose and teal appear only when representing two people or connection energy.
- Metallic gold is restrained.
- Navigation remains obvious.
- Bottom controls do not cover content.
- No repeated generic heart buttons.
- No page resembles a direct competitor copy.
- Story chapters feel distinct.
- Profiles remain easy to scroll.
- Game interactions remain easy to understand.
- Safety screens remain calm and practical.
- Empty and error states remain truthful.

### Complete journey to capture

Welcome → Country → Sign-in → OTP → Age → Build Story → Discover → Open Story → Spark → Mutual Spark → Play → Chemistry → Chat → You

Provide emulator screenshots for each major stage.

---

# 9. Definition of done

The redesign is complete when:

- Shared visual components are implemented.
- Major screens use Chemistry Theatre consistently.
- The profile no longer resembles a standard dating card feed.
- TWINNIN’s game-first identity is obvious.
- Foreground remains easy to use.
- Backgrounds enhance rather than distract.
- Existing functionality remains available.
- No known visual blocker remains.
- A current DEV APK is produced.

---

# 10. Final instruction to Claude

Implement this design directly in the current TWINNIN Flutter repository.

Do not create a new project.

Do not merely produce mockups.

Do not copy competitor branding or layouts pixel-for-pixel.

Do not change approved product wording, game content, security rules, or backend behavior unless a screen-specific requirement explicitly requires an already-approved functional change.

Continue page by page without routine approval checkpoints.

At completion, provide:

- Screens implemented
- Files changed
- Shared components created
- Emulator screenshots
- Remaining visual issues
- Latest DEV APK

