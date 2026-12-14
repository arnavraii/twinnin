/// M2-Design-Tokens §1 — colour.
///
/// Theme is deliberately **not** in the token name (§8): `ink.hi` resolves per mode.
/// A token named `ink.hi.dark` would force every consumer to know the mode, which is
/// how a two-theme system becomes two codebases. So the pairs live here and
/// [Grounds]/[Inks] resolve them from a [Brightness].
library;

import 'dart:ui' show Brightness;

import 'package:flutter/painting.dart';

/// A token whose value depends on the active mode, resolved at the point of use.
class ModeColour {
  const ModeColour({required this.dark, required this.light});

  final Color dark;
  final Color light;

  Color of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// §1.1 / §1.2 — ground. Each step is a *light level*, not a card background.
///
/// `ground0` is reserved to Class A Theatre (M3 rule 1, D-M3-08). No Class B or
/// Class C surface may use it in any mode, navigation chrome included. The
/// resolver in `surface.dart` is what enforces that; these are only the values.
abstract final class Grounds {
  /// Deepest. Behind full-bleed media, game stage surround. Theatre only.
  static const ground0 = ModeColour(
    dark: Color(0xFF0B0A0C),
    light: Color(0xFFFBF9F6), // warm bone — not white
  );

  /// App ground. CR-065 app-wide (2026-11-28): the dark value is the brand's deep black (`BrandGold.black`).
  static const ground1 = ModeColour(
    dark: Color(0xFF090909),
    light: Color(0xFFF4F1EB),
  );

  /// Raised plane — sheets, lit regions.
  static const ground2 = ModeColour(
    dark: Color(0xFF181818), // CR-065: charcoal (`BrandGold.card`)
    light: Color(0xFFEBE6DD),
  );

  /// Highest plane — floating controls, in-game drawer.
  static const ground3 = ModeColour(
    dark: Color(0xFF222120), // CR-065: raised charcoal
    light: Color(0xFFE1DBD0),
  );
}

/// §1.3 — ink. `inkLo` is the floor for text; nothing below it carries text, ever.
abstract final class Inks {
  /// Primary text, display. 17.4:1 dark / 15.1:1 light.
  static const hi = ModeColour(
    dark: Color(0xFFFFFDF5), // CR-065: warm cream (`BrandGold.textPrimary`)
    light: Color(0xFF141317),
  );

  /// Secondary text. 7.8:1 / 8.1:1.
  static const mid = ModeColour(
    dark: Color(
      0xFFB6A78A,
    ), // CR-065: warm grey (`BrandGold.textSecondary`), 8:1 on black
    light: Color(0xFF4A453F),
  );

  /// Tertiary, captions. 4.6:1 / 4.9:1 — the text floor.
  static const lo = ModeColour(
    dark: Color(
      0xFF8F846F,
    ), // CR-065: still the 4.5:1 text floor on black and charcoal
    light: Color(0xFF6E675E),
  );

  /// Hairlines, disabled. **Non-text only** — it fails contrast by design.
  static const faint = ModeColour(
    dark: Color(0xFF4A4232), // CR-065: a warm hairline
    light: Color(0xFFC8C2B6),
  );
}

/// §1.4 — accent. One warm family; there is no secondary accent hue.
///
/// `ember` is the only hue allowed to carry a call to action, and M3 rule 2 caps it
/// at **one filled element per screen**.
abstract final class Accents {
  /// Primary action, brand mark. 4.7:1 on ground1 — **large text and icons only**.
  ///
  /// CR-065 app-wide (2026-11-28): the action accent is the brand's metallic GOLD (`BrandGold.mid`); the name is kept
  /// so every consumer follows without an edit.
  static const ember = Color(0xFFD6A93A);

  /// Accent-coloured small text on dark. 7.9:1 on ground1.
  static const emberText = Color(0xFFF4D97A); // CR-065: `BrandGold.light`

  /// Primary action on daylight ground. 5.4:1 on light ground0.
  static const emberDeep = Color(
    0xFF8A5F10,
  ); // CR-065: deep gold for a light ground (unused while the app is dark)

  /// Chemistry score, highlights. Decorative and numeric; never a lone state signal.
  static const gold = Color(0xFFD9A441);

  /// The accent that may carry a call to action in [brightness].
  static Color action(Brightness brightness) =>
      brightness == Brightness.dark ? ember : emberDeep;

  /// The accent that may carry *small* text in [brightness]. Below 24pt, `ember`
  /// itself is not permitted to carry text (§1.4, §2.6 of CLAUDE.md rule 26).
  static Color text(Brightness brightness) =>
      brightness == Brightness.dark ? emberText : emberDeep;
}

/// §1.5 — intensity light. The light temperature of a game stage *is* the
/// escalation signal (FDD 5.9); it never appears as a coloured badge or a bar.
///
/// Three simultaneous signals carry the level so none is colour-alone (WCAG 1.4.1):
/// light hue, pool radius and falloff, and an explicit text label.
enum IntensityLight {
  icebreaker(Color(0xFF8FA8C4)),
  romantic(Color(0xFFE0A878)),
  flirty(Color(0xFFDD7F74)),
  chemistry(Color(0xFFD4553F)),

  /// Modelled, no content authored (M0 S4). Reserved.
  spicy(Color(0xFFA8304A));

  const IntensityLight(this.hue);

  final Color hue;
}

/// §1.6 — semantic. `danger` is never used for a game mismatch: different answers
/// are content, not failure.
abstract final class States {
  static const success = ModeColour(
    dark: Color(0xFF6FA86B),
    light: Color(0xFF3E7A3C),
  );
  static const caution = ModeColour(
    dark: Color(0xFFC98B2E),
    light: Color(0xFF8A5E13),
  );
  static const danger = ModeColour(
    dark: Color(0xFFC1503F),
    light: Color(0xFF9A3528),
  );
  static const info = ModeColour(
    dark: Color(0xFF7E97B8),
    light: Color(0xFF3F5F8A),
  );
}

/// §1.7 — scrim. How photography carries text without a card.
///
/// Any text over media sits on one of these. No text is ever placed on raw
/// photography, because contrast would then depend on the user's own photo.
abstract final class Scrims {
  /// Text over full-bleed media, over the bottom 45%.
  static Gradient text(Brightness brightness) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: brightness == Brightness.dark
        ? const [Color(0x000B0A0C), Color(0xB80B0A0C)] // 0% → 72%
        : const [Color(0x001A1714), Color(0x941A1714)], // 0% → 58%
    stops: const [0.55, 1.0],
  );

  /// Status area and overlaid controls, over the top 18%.
  static const top = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x7A0B0A0C), Color(0x000B0A0C)], // 48% → 0%
    stops: [0.0, 0.18],
  );

  /// Deepens with intensity level. Theatre.
  static const vignette = RadialGradient(
    radius: 0.9,
    colors: [Color(0x000B0A0C), Color(0x660B0A0C)], // → 40% at the edges
    stops: [0.55, 1.0],
  );

  /// The game stage light pool, from the light position.
  static RadialGradient stage(
    IntensityLight level, {
    Alignment from = Alignment.topCenter,
  }) => RadialGradient(
    center: from,
    radius: 0.72,
    colors: [
      level.hue.withValues(alpha: 0.16),
      level.hue.withValues(alpha: 0.0),
    ],
  );
}

/// THIRD-PARTY MANDATED MARKS — not Twinnin's palette, and never used for anything else.
///
/// Google Maps Platform's attribution policy (read 2026-11-17) permits the "Google Maps"
/// text attribution in exactly three colours: white, black `#1F1F1F` and grey `#5E5E5E`,
/// at 4.5:1 contrast or better. None of the Nocturne inks is one of them, so the values
/// live here as tokens of their own rather than as literals in a widget (rule 71) — and
/// rather than borrowing an ink that is merely close, which would be a different colour
/// from the one the policy names.
abstract final class ProviderMarks {
  /// The "Google Maps" attribution text, per mode: white on the dark grounds, `#1F1F1F`
  /// on the light ones. Both clear 4.5:1 against every Class B/C ground.
  static const googleMaps = ModeColour(
    dark: Color(0xFFFFFFFF),
    light: Color(0xFF1F1F1F),
  );
}

/// CR-063 (approved 2026-11-27) — the You tab's own palette, an ADDENDUM to M2-Design-Tokens (the baseline is
/// unedited). Used ONLY by `features/account/verification_status_screen.dart`: the account-status banner, the
/// bordered status cards and setting rows, the icon tiles, the "Coming later" pill and the information box.
/// Theatre and game surfaces never use these. Ink on every tint below meets 4.5:1 in its mode.
abstract final class YouPalette {
  /// The account-status banner and the icon tiles: a lavender tint.
  static const bannerTint = ModeColour(
    dark: Color(0xFF1C1A16), // CR-065: warm charcoal
    light: Color(0xFFEFE9FB),
  );
  static const tileTint = ModeColour(
    dark: Color(0xFF26211A),
    light: Color(0xFFF1ECFB),
  );

  /// The shield, the row icons and the pill's text: a deep violet.
  static const glyph = ModeColour(
    dark: Color(0xFFF4D97A), // CR-065: gold
    light: Color(0xFF3F2A8C),
  );

  /// The "Coming later" pill.
  static const pillTint = ModeColour(
    dark: Color(0xFF2E2615),
    light: Color(0xFFEAE2FA),
  );

  /// A real edge around each card and row (CR-063 permits it on this tab only).
  static const edge = ModeColour(
    dark: Color(0x33D6A93A), // CR-065: gold at 20%
    light: Color(0xFFE2DDE8),
  );

  /// The "About verification" box: a blue information tint and its ink.
  static const infoTint = ModeColour(
    dark: Color(0xFF17150F),
    light: Color(0xFFE5EEFB),
  );
  static const infoInk = ModeColour(
    dark: Color(0xFFE9D9A8),
    light: Color(0xFF1F3C73),
  );
}

/// CR-065 (product owner, 2026-11-27) — the premium black-and-metallic-gold identity, ADDENDUM to M2 (the baseline
/// is unedited). Values are taken from the owner's reference project (`D:\Narrate\narrate`, design_tokens.dart), as
/// directed: "for black and golden css use from this project". Adopted SCREEN BY SCREEN, each only on the owner's
/// approval; today ONLY the Welcome screen (ON-02) uses it. Game/Theatre surfaces keep their own rules.
abstract final class BrandGold {
  /// Backgrounds: near-black with micro warmth.
  static const black = Color(0xFF090909);

  /// The 5-stop vertical metallic gradient for the primary action.
  static const highlight = Color(0xFFFFF2B8);
  static const light = Color(0xFFF4D97A);
  static const mid = Color(0xFFD6A93A);
  static const dark = Color(0xFFA77718);
  static const shadow = Color(0xFF6B4A0A);
  static const buttonGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [highlight, light, mid, dark, shadow],
    stops: [0.0, 0.22, 0.5, 0.82, 1.0],
  );

  /// Metallic sheen for the wordmark: light shade, base gold, dark shade.
  static const sheen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFDE7), Color(0xFFFFD700), Color(0xFFD4AF37)],
  );

  /// The Welcome headline (owner spec, 2026-12-02): line 1 in soft ivory, line 2 in a champagne-gold gradient with a
  /// faint warm glow beneath it.
  static const headlineIvory = Color(0xFFF8F5EF);
  static const champagne = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF0A6), Color(0xFFEBC84A), Color(0xFFC68B24)],
  );
  static const champagneGlow = Color(0x40EBC84A);

  /// DISCOVER LANDING (owner's brief, 2026-12-06): the warm ivory of the editorial title and the person's name, the
  /// muted gold hairline around the hero card, and the inactive chapter nodes' champagne.
  static const ivory = Color(0xFFFFF4DA);
  static const hairlineGold = Color(0x66D6A93A);
  static const champagneMuted = Color(0xB3F5E5AE);

  /// The owner's onboarding mockups (2026-12-03): glowing ruby waves along the top and bottom of a screen, drawn from
  /// the logo's ruby. Decoration only — never a state colour (a mismatch is never red, rule 24).
  static const ruby = Color(0xFFE3122E);
  static const rubyDeep = Color(0xFF5A0712);

  /// The gold of the second half of a two-tone title.
  static const titleGold = Color(0xFFE9BE52);

  /// A provider button's brighter gold edge.
  static const providerEdge = Color(0xB3F4D97A);

  /// The provider button (owner's design, 2026-12-03), with the EXACT values of the owner's reference project
  /// (`D:/Narrate/narrate`: `GradientBorderCard` ring and fill, `DT.glowVioletActive()` glow - gold there despite its
  /// name): a diagonal metallic-gold ring, a near-black warm fill with a faint gold inset edge, a warm gold glow.
  static const providerRing = LinearGradient(
    begin: Alignment(-0.643, -0.766),
    end: Alignment(0.643, 0.766),
    colors: [
      Color(0xF2F0B52A),
      Color(0xCCD6A93A),
      Color(0xB3B08426),
      Color(0xA696691C),
      Color(0xB3755212),
      Color(0xE650370A),
    ],
    stops: [0.0, 0.18, 0.30, 0.55, 0.78, 1.0],
  );
  static const providerFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF16110A), Color(0xFF0D0905)],
  );
  static const providerInset = Color(0x33F0B52A);

  /// The Interests mockup (owner, 2026-12-03). A category PANEL: warm near-black lit slightly from above, thin gold
  /// edge.
  static const interestPanelFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1A120C), Color(0xFF0E0A07)],
  );
  static const interestPanelEdge = Color(0x5CC99A3E);

  /// A resting tag: a dark pill with a dim gold edge.
  static const interestChipFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF17110B), Color(0xFF0F0B07)],
  );
  static const interestChipEdge = Color(0x99B8913F);

  /// A chosen tag: a warmer fill, a bright gold edge and a soft gold glow.
  static const interestChipChosenFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2A1E0E), Color(0xFF1A1209)],
  );
  static const interestChipChosenEdge = Color(0xFFF0C44C);
  static const interestChipGlow = Color(0x80E0A830);

  /// A subtle glow INSIDE the ring at its top-left (owner, 2026-12-03): no light falls outside the button.
  static const providerInnerGlow = RadialGradient(
    center: Alignment(-0.92, -1.0),
    radius: 2.6,
    colors: [Color(0x47F0B52A), Color(0x1AD6A93A), Color(0x00D6A93A)],
    stops: [0.0, 0.35, 1.0],
  );

  /// A thin metal edge (outline button, logo slot, 18+ badge): goldLight at 35%.
  static const edge = Color(0x59F4D97A);

  /// Text: warm cream white and a warm grey. Text ON gold is near-black.
  static const textPrimary = Color(0xFFFFFDF5);
  static const textSecondary = Color(0xFFB6A78A);
  static const onGold = Color(0xFF090909);

  /// Screen 2: a dark charcoal selection card (reference `bgCard1`), its resting edge (`borderDefault`, 14%) and the
  /// solid gold edge of a SELECTED card.
  static const card = Color(0xFF181818);
  static const cardEdge = Color(0x24D6A93A);
  static const selectedEdge = mid;

  /// CR-065 app-wide: the person's OWN chat bubble — charcoal warmed toward gold. Cream text on it is 14:1.
  static const mineBubble = Color(0xFF2A2416);

  /// The back control's ring: gold at 70% (the owner's About You reference).
  static const ring = Color(0xB3D6A93A);

  /// TWINNIN UI redesign §3.1: an unselected photo segment over a photograph (champagne at 28%).
  static const segmentIdle = Color(0x47F5E5AE);

  /// TWINNIN UI redesign §3.2: the Play hero panel — charcoal lifted by a faint gold glow at its top-left corner.
  static const heroPanel = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A2416), Color(0xFF181818), Color(0xFF121212)],
    stops: [0, 0.55, 1],
  );

  /// TWINNIN UI redesign §3.1: the dark veil behind a control that floats on a photograph (black at 55%), so the
  /// control stays legible whatever the photo is.
  static const veil = Color(0x8C090909);

  // ---------------------------------------------------------------- CHEMISTRY THEATRE (owner's design spec, 2026-12-05)
  /// Obsidian and charcoal: the structure. Gold stays an accent, never the default for text or borders.
  static const obsidian = Color(0xFF070708);
  static const charcoal = Color(0xFF151517);
  static const charcoalHigh = Color(0xFF202023);
  static const bronze = Color(0xFF8C6400);
  static const brightGold = Color(0xFFF0C94A);
  static const champagneSolid = Color(0xFFF5E5AE);
  static const textMuted = Color(0xFF7D776D);

  /// The two people's ENERGY: one rose, one teal. Used ONLY where two people or their connection are represented —
  /// never as a state colour (a mismatch is never red, rule 24), never as a button fill.
  static const roseDeep = Color(0xFF7D164A);
  static const rose = Color(0xFFB42A68);
  static const tealDeep = Color(0xFF0D6971);
  static const teal = Color(0xFF18A0A3);

  /// NEON HEART (Spark Profile, 2026-12-10): the heart's pink-magenta sides and the warm amber backlight behind the
  /// two silhouettes. Backdrop light only — never text, a fill, a border on a control, or a state colour.
  static const neonPink = Color(0xFFE0418C);
  static const amber = Color(0xFFE8902E);

  /// PROFILE DASHBOARD (2026-12-10): the Edit Story card — charcoal warmed by a faint muted-magenta light at its
  /// top-left, the story's counterpart to [heroPanel]'s gold. A surface tint only: never text, a state colour or a fill
  /// on a button. Cream text on its darkest stop is over 14:1.
  static const storyPanel = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B1422), Color(0xFF181417), Color(0xFF121212)],
    stops: [0, 0.55, 1],
  );
  static const storyEdge = Color(0x59A83D73);
}
