/// The You tab — CR-063 (approved by the product owner 2026-11-27): built to the owner's reference screenshot.
///
/// CR-063 AMENDS three rules for THIS screen only, and nowhere else:
///   * rule 64 — a combined **account-status banner** is permitted on the person's OWN You tab. It is derived from
///     the separate statuses, which stay separate below it, and it is never shown to another user, on a profile, a
///     card or in Discover (`test/you_tab_test.dart` pins that it is built only here);
///   * rules 22 / 71 — bordered rounded status cards and setting rows are permitted on this tab (Theatre and game
///     surfaces are unaffected);
///   * rule 22 (accent) — the lavender tint, the blue information box and green ticks come from [YouPalette], an
///     addendum to the M2 tokens.
///
/// UNCHANGED (CR-027 §2.6): photo and identity verification are NOT offered and render as "Not offered yet" with a
/// line saying it is not something the person is missing — never as a negative, never hidden. Age eligibility never
/// establishes identity, so the banner never says "verified" alone.
///
/// Content corrections CR-063 recorded: the reference's "Security: Password and sign-in" is FALSE (Twinnin has no
/// passwords), so the row is "Sign-in"; the reference dropped working features, so "Your profile" and "Settings" rows
/// open them; Blocked accounts sits under Privacy; Safety resources sits under Help & support.
///
/// **TWINNIN UI redesign §3.4 (2026-12-01).** The tab is now a structured overview: the person (their photo, name and
/// Edit profile — `you_header.dart`), the account-status banner as an entry that opens the five separate statuses on
/// their own page (banner on top, every status separately beneath it, exactly as CR-063 built them), then grouped
/// sections — Your profile, Settings, Safety and privacy — and Help & support. Every row is the same callback as
/// before, absent (never inert) when it is null. No completion percentage: none can be computed honestly here.
/// Membership & Boosts is NOT shown — the pricing/packaging gate is not opened.
///
/// **Unified profile redesign (owner, 2026-12-05).** The tab is now three destinations under the person: EDIT YOUR
/// STORY (the primary one — photos, questions, about you, Secret Spark, preview), SAFETY & PRIVACY (verification
/// status, safety, blocked accounts, privacy requests and account settings — every existing row, moved one tap down) and
/// MEMBERSHIP & CONNECT MINUTES (the server's plan; nothing offered for sale — the pricing gate is still not opened).
/// Help & support stays on the tab itself: it is never gated and never more than one tap away.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/brand_gold.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/eligibility.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';
import '../shared/settings_group.dart';

class VerificationStatusScreen extends StatelessWidget {
  const VerificationStatusScreen({
    required this.status,
    this.onNotifications,
    this.onHelp,
    this.onRestriction,
    this.onLanguage,
    this.languageLabel,
    this.onRegion,
    this.onBlocked,
    this.onSafetyResources,
    this.onPrivacy,
    this.onSignOut,
    this.header,
    this.onSafetyCentre,
    this.onEditStory,
    this.onMembership,
    super.key,
  });

  /// The unified editor (2026-12-05). Null where there is no profile to edit yet (not eligible) or no server.
  final VoidCallback? onEditStory;

  /// Membership & Connect Minutes. Null where there is no server.
  final VoidCallback? onMembership;

  /// UI redesign §3.5: the Safety Centre. When set, it replaces the separate safety rows on this tab (they are all
  /// inside it). Null in a build with no server, where the rows are listed here instead.
  final VoidCallback? onSafetyCentre;

  final EligibilityStatus status;

  /// The person at the top of the tab (`YouProfileHeader`). Null in a build with no server.
  final Widget? header;

  /// M8-C. Null where there is no server to ask; the row is then ABSENT rather than disabled.
  final VoidCallback? onNotifications;

  /// M10-D. AC-13 Help & support. Null only in a build with no server. Never gated.
  final VoidCallback? onHelp;

  /// M11-A. SF-09, present only while the server says the account is restricted.
  final VoidCallback? onRestriction;

  // AC-04 to AC-10, AC-14, SF-05 and sign-out (now on Safety & privacy). Each is null where it cannot work (no server,
  // or not yet eligible), and its row is then ABSENT, never inert. Profile editing is [onEditStory].

  final VoidCallback? onLanguage;

  /// The current language's endonym, shown as the Language row's detail.
  final String? languageLabel;
  final VoidCallback? onRegion;
  final VoidCallback? onBlocked;
  final VoidCallback? onSafetyResources;
  final VoidCallback? onPrivacy;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    void openSafetyPrivacy() => Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => SafetyPrivacyScreen(
          status: status,
          onBack: () => Navigator.of(routeContext).maybePop(),
          onSafetyCentre: onSafetyCentre,
          onSafetyResources: onSafetyResources,
          onBlocked: onBlocked,
          onPrivacy: onPrivacy,
          onNotifications: onNotifications,
          onLanguage: onLanguage,
          languageLabel: languageLabel,
          onRegion: onRegion,
          onSignOut: onSignOut,
        ),
      ),
    );

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s8),
            Semantics(
              header: true,
              child: TwinninText.displayL(l10n.statusTitle),
            ),
            const SizedBox(height: Space.s5),

            if (onRestriction != null) ...[
              _NavCard(
                icon: Icons.report_gmailerrorred_outlined,
                title: l10n.youRestrictedRow,
                detail: l10n.youRestrictedDetail,
                onTap: onRestriction!,
              ),
              const SizedBox(height: Space.s4),
            ],

            if (header != null) ...[header!, const SizedBox(height: Space.s5)],

            // THE THREE DESTINATIONS. Edit your story is the primary one — the one gold-filled element on the tab.
            if (onEditStory != null) ...[
              _Destination(
                icon: Icons.auto_stories_outlined,
                title: l10n.youEditStoryCard,
                detail: l10n.youEditStoryCardDetail,
                primary: true,
                onTap: onEditStory!,
              ),
              const SizedBox(height: Space.s3),
            ],
            _Destination(
              icon: Icons.shield_outlined,
              title: l10n.youSafetyPrivacyCard,
              detail: l10n.youSafetyPrivacyCardDetail,
              onTap: openSafetyPrivacy,
            ),
            if (onMembership != null) ...[
              const SizedBox(height: Space.s3),
              _Destination(
                icon: Icons.workspace_premium_outlined,
                title: l10n.youMembershipCard,
                detail: l10n.youMembershipCardDetail,
                onTap: onMembership!,
              ),
            ],
            const SizedBox(height: Space.s6),
            if (onHelp != null)
              SettingsGroup(
                title: null,
                items: [
                  GroupItem(
                    Icons.help_outline,
                    l10n.youHelpRow,
                    l10n.youHelpCardDetail,
                    onHelp!,
                  ),
                ],
              ),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

/// SAFETY & PRIVACY (2026-12-05): the account status (banner → the five separate statuses), every safety path, privacy
/// requests and the account settings — the same callbacks the You tab used to list, each ABSENT (never inert) when null.
/// Nothing new: no new verification, no biometric anything (rules 12, 64, 65).
class SafetyPrivacyScreen extends StatelessWidget {
  const SafetyPrivacyScreen({
    required this.status,
    required this.onBack,
    this.onSafetyCentre,
    this.onSafetyResources,
    this.onBlocked,
    this.onPrivacy,
    this.onNotifications,
    this.onLanguage,
    this.languageLabel,
    this.onRegion,
    this.onSignOut,
    super.key,
  });

  final EligibilityStatus status;
  final VoidCallback onBack;
  final VoidCallback? onSafetyCentre;
  final VoidCallback? onSafetyResources;
  final VoidCallback? onBlocked;
  final VoidCallback? onPrivacy;
  final VoidCallback? onNotifications;
  final VoidCallback? onLanguage;
  final String? languageLabel;
  final VoidCallback? onRegion;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    void openStatus() => Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => AccountStatusScreen(
          status: status,
          onBack: () => Navigator.of(routeContext).maybePop(),
        ),
      ),
    );
    final safety = <GroupItem>[
      if (onSafetyCentre != null)
        GroupItem(
          Icons.shield_outlined,
          l10n.safetyCentreTitle,
          l10n.safetyCentreDetail,
          onSafetyCentre!,
        )
      else if (onSafetyResources != null)
        GroupItem(
          Icons.health_and_safety_outlined,
          l10n.youSafetyResourcesRow,
          l10n.youSafetyResourcesDetail,
          onSafetyResources!,
        ),
      if (onBlocked != null)
        GroupItem(
          Icons.block,
          l10n.youBlockedRow,
          l10n.youBlockedDetail,
          onBlocked!,
        ),
      if (onPrivacy != null)
        GroupItem(
          Icons.download_outlined,
          l10n.youPrivacyRow,
          l10n.youPrivacyDetail,
          onPrivacy!,
        ),
    ];
    final account = <GroupItem>[
      if (onNotifications != null)
        GroupItem(
          Icons.notifications_none,
          l10n.youNotificationsRow,
          l10n.youNotificationsDetail,
          onNotifications!,
        ),
      if (onLanguage != null)
        GroupItem(
          Icons.translate,
          l10n.youLanguageRow,
          languageLabel,
          onLanguage!,
        ),
      if (onRegion != null)
        GroupItem(
          Icons.public,
          l10n.youRegionRow,
          l10n.youRegionDetail,
          onRegion!,
        ),
      if (onSignOut != null)
        GroupItem(
          Icons.lock_outline,
          l10n.youSignInRow,
          l10n.youSignInRowDetail,
          () => Navigator.of(context).push(
            PageRouteBuilder<void>(
              pageBuilder: (routeContext, _, _) => _YouListScreen(
                title: l10n.youSignInRow,
                intro: l10n.youSignInExplain,
                rows: [
                  _SubRow(
                    l10n.youSignOutRow,
                    l10n.youSignOutDetail,
                    onSignOut!,
                  ),
                ],
                onBack: () => Navigator.of(routeContext).maybePop(),
              ),
            ),
          ),
        ),
    ];
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: onBack),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s6),
            Semantics(
              header: true,
              child: TwinninText.displayM(l10n.safetyPrivacyTitle),
            ),
            const SizedBox(height: Space.s5),
            Semantics(
              header: true,
              child: TwinninText.label(l10n.safetyPrivacyVerification),
            ),
            const SizedBox(height: Space.s2),
            _StatusBanner(status: status, onTap: openStatus),
            const SizedBox(height: Space.s6),
            if (safety.isNotEmpty)
              SettingsGroup(title: l10n.safetyPrivacySafety, items: safety),
            if (account.isNotEmpty)
              SettingsGroup(title: l10n.safetyPrivacyAccount, items: account),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

/// One of the You tab's three destinations: a large row with its icon, name and what it holds. The primary one is
/// gold metal; the others are quiet.
class _Destination extends StatelessWidget {
  const _Destination({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ink = primary ? BrandGold.onGold : BrandGold.textPrimary;
    final sub = primary ? BrandGold.onGold : BrandGold.textSecondary;
    return Semantics(
      button: true,
      container: true,
      child: BrandTap(
        radius: BorderRadius.circular(Radii.object),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s5,
            vertical: Space.s4,
          ),
          decoration: BoxDecoration(
            gradient: primary ? BrandGold.sheen : null,
            color: primary ? null : BrandGold.black,
            borderRadius: BorderRadius.circular(Radii.object),
            border: primary ? null : Border.all(color: BrandGold.cardEdge),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  icon,
                  size: 28,
                  color: primary ? BrandGold.onGold : BrandGold.light,
                ),
              ),
              const SizedBox(width: Space.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrandText(
                      title,
                      TypeScale.title.copyWith(fontWeight: FontWeight.w600),
                      ink,
                    ),
                    const SizedBox(height: 2),
                    BrandText(detail, TypeScale.body, sub),
                  ],
                ),
              ),
              const SizedBox(width: Space.s2),
              ExcludeSemantics(
                child: Icon(Icons.chevron_right, size: 24, color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The five separate statuses, on their own page: the banner first, every status beneath it, then what
/// verification means here. Exactly CR-063's cards, moved one tap down.
class AccountStatusScreen extends StatelessWidget {
  const AccountStatusScreen({required this.status, this.onBack, super.key});

  final EligibilityStatus status;

  /// Null only where the page is shown on its own (a snapshot); the app always passes one.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: onBack == null ? null : BackChrome(onBack: onBack!),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s6),
            Semantics(
              header: true,
              child: TwinninText.displayM(l10n.youStatusLabel),
            ),
            const SizedBox(height: Space.s2),
            TwinninText.bodyL(l10n.youAccountSubtitle, ink: InkLevel.mid),
            const SizedBox(height: Space.s6),
            _StatusBanner(status: status),
            const SizedBox(height: Space.s4),
            _StatusCard(
              label: l10n.statusAgeEligible,
              value: status.canInteract
                  ? l10n.statusAgeEligibleYes
                  : l10n.statusAgeEligiblePending,
              note: l10n.statusAgeEligibleNote,
              state: status.canInteract
                  ? _CardState.confirmed
                  : _CardState.pending,
            ),
            _StatusCard(
              label: l10n.statusAccountVerified,
              value: status.accountVerified
                  ? l10n.statusAccountVerifiedYes
                  : l10n.statusAccountVerifiedNo,
              note: l10n.statusAccountVerifiedNote,
              state: status.accountVerified
                  ? _CardState.confirmed
                  : _CardState.pending,
            ),
            _CapabilityCard(
              label: l10n.statusPhotoVerified,
              capability: status.photoVerification,
            ),
            _CapabilityCard(
              label: l10n.statusIdentityVerified,
              capability: status.identityVerification,
            ),
            const SizedBox(height: Space.s2),
            const _AboutVerification(),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- the banner (CR-063, this tab only)

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, this.onTap});

  final EligibilityStatus status;

  /// On the tab, the banner opens the separate statuses. On the status page itself it is not a control.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final b = SurfaceScope.of(context).brightness;
    // Derived from the separate statuses, never stored and never a status of its own: both established reads
    // "Partially verified" (photo and identity are not offered); anything outstanding reads "Not finished yet".
    final complete = status.canInteract && status.accountVerified;
    final banner = Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(Space.s6),
        decoration: BoxDecoration(
          color: YouPalette.bannerTint.of(b),
          borderRadius: Shapes.object,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.verified_user_outlined,
                size: IconSpec.prominent * 1.4,
                color: YouPalette.glyph.of(b),
              ),
            ),
            const SizedBox(width: Space.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TwinninText.label(l10n.youStatusLabel),
                  const SizedBox(height: Space.s1),
                  TwinninText.displayM(
                    complete ? l10n.youStatusPartial : l10n.youStatusSetup,
                  ),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(
                    complete
                        ? l10n.youStatusPartialNote
                        : l10n.youStatusSetupNote,
                    ink: InkLevel.hi,
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: Space.s2),
              ExcludeSemantics(
                child: Icon(Icons.chevron_right, color: YouPalette.glyph.of(b)),
              ),
            ],
          ],
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) return banner;
    return Semantics(
      button: true,
      child: BrandTap(radius: Shapes.object, onTap: tap, child: banner),
    );
  }
}

// ---------------------------------------------------------------- the status cards

enum _CardState { confirmed, pending, notOffered }

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final b = SurfaceScope.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s3),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: Shapes.object,
          border: Border.all(color: YouPalette.edge.of(b)),
        ),
        child: child,
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.label,
    required this.value,
    required this.note,
    required this.state,
  });

  final String label;
  final String value;
  final String note;
  final _CardState state;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final surface = SurfaceScope.of(context);
    final b = surface.brightness;
    // Two signals, never colour alone: a glyph and the word itself.
    final Widget mark = switch (state) {
      _CardState.confirmed => Container(
        width: IconSpec.prominent * 1.25,
        height: IconSpec.prominent * 1.25,
        decoration: BoxDecoration(
          color: States.success.of(b),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.check,
          size: IconSpec.standard,
          color: Grounds.ground1.light,
        ),
      ),
      // Pending is NOT danger and NOT caution: a step is simply outstanding.
      _CardState.pending => Icon(
        Icons.radio_button_unchecked,
        size: IconSpec.prominent * 1.25,
        color: surface.inkLo,
      ),
      _CardState.notOffered => Icon(
        Icons.remove_circle_outline,
        size: IconSpec.prominent * 1.25,
        color: surface.inkLo,
      ),
    };
    return _Card(
      child: MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(Space.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(child: mark),
              const SizedBox(width: Space.s4),
              Container(
                width: 1,
                height: Space.s10 * 1.6,
                color: YouPalette.edge.of(b),
              ),
              const SizedBox(width: Space.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TwinninText.caption(
                            label.toUpperCase(),
                            ink: InkLevel.mid,
                          ),
                        ),
                        if (state == _CardState.notOffered) ...[
                          _ComingLater(text: l10n.youComingLater),
                          const SizedBox(width: Space.s2),
                          Icon(
                            Icons.info_outline,
                            size: IconSpec.standard,
                            color: surface.inkLo,
                            semanticLabel: l10n.youMoreInfo,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: Space.s1),
                    TwinninText.title(value),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: Space.s1),
                      TwinninText.body(note, ink: InkLevel.mid),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders a [Capability] honestly: [CapabilityUnavailable] is **not** a false value.
class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({required this.label, required this.capability});

  final String label;
  final Capability capability;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return switch (capability) {
      CapabilityUnavailable() => _StatusCard(
        label: label,
        value: l10n.statusNotOffered,
        note: l10n.statusCapabilityNote,
        state: _CardState.notOffered,
      ),
      CapabilityKnown(:final value) => _StatusCard(
        label: label,
        value: value
            ? l10n.statusAccountVerifiedYes
            : l10n.statusAccountVerifiedNo,
        note: '',
        state: value ? _CardState.confirmed : _CardState.pending,
      ),
    };
  }
}

class _ComingLater extends StatelessWidget {
  const _ComingLater({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final b = SurfaceScope.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s2,
        vertical: Space.s1 / 2,
      ),
      decoration: ShapeDecoration(
        color: YouPalette.pillTint.of(b),
        shape: Shapes.pillBorder,
      ),
      child: _Tinted(text, TypeScale.caption, YouPalette.glyph.of(b)),
    );
  }
}

class _AboutVerification extends StatelessWidget {
  const _AboutVerification();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final b = SurfaceScope.of(context).brightness;
    final ink = YouPalette.infoInk.of(b);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: YouPalette.infoTint.of(b),
          borderRadius: Shapes.object,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.info_outline,
                size: IconSpec.prominent,
                color: ink,
              ),
            ),
            const SizedBox(width: Space.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Tinted(l10n.youAboutTitle, TypeScale.title, ink),
                  const SizedBox(height: Space.s1),
                  _Tinted(l10n.youAboutBody, TypeScale.body, ink),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Text in a [YouPalette] ink, with the same dynamic-type handling as [TwinninText].
class _Tinted extends StatelessWidget {
  const _Tinted(this.data, this.style, this.colour);

  final String data;
  final TextStyle style;
  final Color colour;

  @override
  Widget build(BuildContext context) => Text(
    data,
    textScaler: TextScaler.noScaling,
    style: DynamicType.resolve(
      style.copyWith(color: colour),
      scaler: MediaQuery.textScalerOf(context),
    ),
  );
}

// ---------------------------------------------------------------- the setting rows

class _NavCard extends StatelessWidget {
  const _NavCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final b = surface.brightness;
    return _Card(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s4,
                vertical: Space.s3,
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: IconSpec.prominent * 1.5,
                      height: IconSpec.prominent * 1.5,
                      decoration: BoxDecoration(
                        color: YouPalette.tileTint.of(b),
                        borderRadius: Shapes.mediaInset,
                      ),
                      child: Icon(
                        icon,
                        size: IconSpec.standard,
                        color: YouPalette.glyph.of(b),
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TwinninText.title(title),
                        if (detail != null)
                          TwinninText.body(detail!, ink: InkLevel.mid),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.s2),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      size: IconSpec.standard,
                      color: surface.inkMid,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SubRow {
  const _SubRow(this.title, this.detail, this.onTap);

  final String title;
  final String? detail;
  final VoidCallback onTap;
}

/// The list a You-tab row opens: the existing rows, unchanged, under the row's own title.
class _YouListScreen extends StatelessWidget {
  const _YouListScreen({
    required this.title,
    required this.rows,
    required this.onBack,
    this.intro,
  });

  final String title;
  final String? intro;
  final List<_SubRow> rows;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => TwinninScreen(
    surfaceClass: SurfaceClass.workshop,
    chrome: BackChrome(onBack: onBack),
    child: ContentColumn(
      child: ListView(
        children: [
          const SizedBox(height: Space.s6),
          Semantics(header: true, child: TwinninText.displayM(title)),
          if (intro != null) ...[
            const SizedBox(height: Space.s4),
            TwinninText.body(intro!, ink: InkLevel.mid),
          ],
          const SizedBox(height: Space.s4),
          for (final r in rows)
            ChoiceRow(title: r.title, detail: r.detail, onTap: r.onTap),
          const SizedBox(height: Space.s10),
        ],
      ),
    ),
  );
}
