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

import 'package:flutter/material.dart' show Icons, Tooltip;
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
    this.onDatingPreferences,
    this.onPersonalDetails,
    this.onPhotoVerification,
    super.key,
  });

  /// CR-085: PHOTO VERIFICATION (video selfie, manual review — built disabled). Its own row on Safety & privacy; the
  /// screen it opens says plainly when it is not available yet. Null with no server or before eligibility.
  final VoidCallback? onPhotoVerification;

  /// EDIT STORY — the public-facing profile editor. The photo's pencil and the Edit Story card open it. Null where there
  /// is no profile to edit yet (not eligible) or no server: both entry points are then ABSENT.
  final VoidCallback? onEditStory;

  /// DATING PREFERENCES (Profile Experience redesign, 2026-12-10): the header's filter icon and the card. Null where
  /// there is nothing to set yet (not eligible) or no server.
  final VoidCallback? onDatingPreferences;

  /// PERSONAL DETAILS on Account Settings: the Profile Details panel (gender, height, lifestyle…). Null where there is
  /// no profile yet or no server.
  final VoidCallback? onPersonalDetails;

  /// Membership & Connect Minutes. Null where there is no server.
  final VoidCallback? onMembership;

  /// UI redesign §3.5: the Safety Centre. When set, it replaces the separate safety rows (they are all inside it).
  final VoidCallback? onSafetyCentre;

  final EligibilityStatus status;

  /// The person at the top of the dashboard (`YouProfileHeader`). Null in a build with no server.
  final Widget? header;

  /// M8-C. Null where there is no server to ask; the row is then ABSENT rather than disabled.
  final VoidCallback? onNotifications;

  /// M10-D. AC-13 Help & support. Null only in a build with no server. Never gated, never more than one tap away.
  final VoidCallback? onHelp;

  /// M11-A. SF-09, present only while the server says the account is restricted.
  final VoidCallback? onRestriction;

  // AC-04 to AC-10, AC-14, SF-05 and sign-out. Each is null where it cannot work (no server, or not yet eligible), and
  // its row is then ABSENT, never inert.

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
          onPhotoVerification: onPhotoVerification,
        ),
      ),
    );

    void openAccountSettings() => Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => AccountSettingsScreen(
          onBack: () => Navigator.of(routeContext).maybePop(),
          onPersonalDetails: onPersonalDetails,
          onNotifications: onNotifications,
          onLanguage: onLanguage,
          languageLabel: languageLabel,
          onRegion: onRegion,
          onSafetyPrivacy: openSafetyPrivacy,
          onSignOut: onSignOut,
        ),
      ),
    );

    // The dashboard's quieter rows: one grouped surface, the same callbacks as before.
    final rows = <GroupItem>[
      GroupItem(
        Icons.shield_outlined,
        l10n.youSafetyPrivacyCard,
        l10n.profileHubSafetyDetail,
        openSafetyPrivacy,
      ),
      GroupItem(
        Icons.settings_outlined,
        l10n.profileHubAccountSettings,
        l10n.profileHubAccountDetail,
        openAccountSettings,
      ),
      if (onMembership != null)
        GroupItem(
          Icons.workspace_premium_outlined,
          l10n.youMembershipCard,
          l10n.youMembershipCardDetail,
          onMembership!,
        ),
      if (onHelp != null)
        GroupItem(
          Icons.help_outline,
          l10n.youHelpRow,
          l10n.youHelpCardDetail,
          onHelp!,
        ),
    ];

    return TwinninScreen(
      background: const TwinninChemistryBackground(
        variant: ChemistryVariant.you,
      ),
      surfaceClass: SurfaceClass.workshop,
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s3),
            // HEADER: the brand, then Dating Preferences (filter) and Account Settings (gear) — two destinations.
            _DashboardHeader(
              title: l10n.statusTitle,
              onDatingPreferences: onDatingPreferences,
              onAccountSettings: openAccountSettings,
            ),
            const SizedBox(height: Space.s4),

            if (onRestriction != null) ...[
              _NavCard(
                icon: Icons.report_gmailerrorred_outlined,
                title: l10n.youRestrictedRow,
                detail: l10n.youRestrictedDetail,
                onTap: onRestriction!,
              ),
              const SizedBox(height: Space.s4),
            ],

            if (header != null) ...[header!, const SizedBox(height: Space.s6)],

            // MANAGE YOUR PROFILE: the two things people come here for.
            if (onEditStory != null || onDatingPreferences != null) ...[
              Semantics(
                header: true,
                child: BrandText(
                  l10n.profileHubManage,
                  TypeScale.title.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.textPrimary,
                ),
              ),
              const SizedBox(height: Space.s3),
              _ManageCards(
                onEditStory: onEditStory,
                onDatingPreferences: onDatingPreferences,
              ),
              const SizedBox(height: Space.s5),
            ],

            SettingsGroup(title: null, items: rows),
            const SizedBox(height: Space.s8),
          ],
        ),
      ),
    );
  }
}

/// The dashboard's top line: the brand on the left; Dating Preferences (filter) and Account Settings (gear) on the
/// right. Each icon is a 48 dp target with a tooltip AND a spoken label — never an icon alone for a screen reader.
class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.title,
    required this.onAccountSettings,
    this.onDatingPreferences,
  });

  /// The tab's name, announced as the screen's heading (the brand is decoration beside it).
  final String title;
  final VoidCallback? onDatingPreferences;
  final VoidCallback onAccountSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: title,
            excludeSemantics: true,
            child: Row(
              children: [
                const Image(
                  image: BrandLogoHeader.logo,
                  width: 36,
                  height: 36,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: Space.s2),
                Flexible(
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: BrandGold.sheen.createShader,
                    child: BrandText(
                      l10n.appName.toUpperCase(),
                      TypeScale.title.copyWith(
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w600,
                      ),
                      BrandGold.mid,
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onDatingPreferences != null)
          _HeaderIcon(
            key: const ValueKey('hub-dating-preferences'),
            icon: Icons.tune_rounded,
            label: l10n.profileHubDatingPrefs,
            onTap: onDatingPreferences!,
          ),
        _HeaderIcon(
          key: const ValueKey('hub-account-settings'),
          icon: Icons.settings_outlined,
          label: l10n.profileHubAccountSettings,
          onTap: onAccountSettings,
        ),
      ],
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: BrandTap(
        radius: BorderRadius.circular(24),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 48,
          child: Icon(icon, size: 24, color: BrandGold.light),
        ),
      ),
    ),
  );
}

/// The two main actions — Edit Story (a faint muted-magenta light) and Dating Preferences (warm gold). Side by side
/// where they fit; stacked on a narrow screen or at large text, so nothing is clipped.
class _ManageCards extends StatelessWidget {
  const _ManageCards({this.onEditStory, this.onDatingPreferences});

  final VoidCallback? onEditStory;
  final VoidCallback? onDatingPreferences;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final cards = [
      if (onEditStory != null)
        _ActionCard(
          key: const ValueKey('hub-edit-story-card'),
          icon: Icons.edit_outlined,
          title: l10n.profileHubEditStory,
          detail: l10n.profileHubEditStoryDetail,
          fill: BrandGold.storyPanel,
          edge: BrandGold.storyEdge,
          onTap: onEditStory!,
        ),
      if (onDatingPreferences != null)
        _ActionCard(
          key: const ValueKey('hub-dating-preferences-card'),
          icon: Icons.tune_rounded,
          title: l10n.profileHubDatingPrefs,
          detail: l10n.profileHubDatingPrefsDetail,
          fill: BrandGold.heroPanel,
          edge: BrandGold.cardEdge,
          onTap: onDatingPreferences!,
        ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final sideBySide =
            cards.length == 2 && box.maxWidth >= 300 && scale <= 1.3;
        if (!sideBySide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: Space.s3),
                cards[i],
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: Space.s3),
              Expanded(child: cards[1]),
            ],
          ),
        );
      },
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.fill,
    required this.edge,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Gradient fill;
  final Color edge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title. $detail',
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(Radii.object),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 128),
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          gradient: fill,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(color: edge),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 26, color: BrandGold.light),
                const Spacer(),
                const Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: BrandGold.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: Space.s4),
            BrandText(
              title,
              TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
              BrandGold.textPrimary,
            ),
            const SizedBox(height: 2),
            BrandText(detail, TypeScale.caption, BrandGold.textSecondary),
          ],
        ),
      ),
    ),
  );
}

/// SAFETY & PRIVACY: the account status (banner → the five separate statuses), every safety path and privacy requests.
/// Since the Profile Experience redesign (2026-12-10) the account rows (notifications, language, region, sign-in) live
/// on ACCOUNT SETTINGS, which links back here. Nothing new: no new verification, no biometric anything (rules 12, 64,
/// 65). Each row is ABSENT (never inert) when its callback is null.
class SafetyPrivacyScreen extends StatelessWidget {
  const SafetyPrivacyScreen({
    required this.status,
    required this.onBack,
    this.onSafetyCentre,
    this.onSafetyResources,
    this.onBlocked,
    this.onPrivacy,
    this.onPhotoVerification,
    super.key,
  });

  final EligibilityStatus status;
  final VoidCallback onBack;
  final VoidCallback? onSafetyCentre;
  final VoidCallback? onSafetyResources;
  final VoidCallback? onBlocked;
  final VoidCallback? onPrivacy;
  final VoidCallback? onPhotoVerification;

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
    return TwinninScreen(
      background: const TwinninChemistryBackground(
        variant: ChemistryVariant.safety,
      ),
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
            // CR-085: photo verification is its OWN status and its own place (rule 64) — never folded into the banner.
            if (onPhotoVerification != null) ...[
              const SizedBox(height: Space.s4),
              SettingsGroup(
                title: null,
                items: [
                  GroupItem(
                    Icons.verified_user_outlined,
                    l10n.verifyTitle,
                    l10n.verifyRowDetail,
                    onPhotoVerification!,
                  ),
                ],
              ),
            ],
            const SizedBox(height: Space.s6),
            if (safety.isNotEmpty)
              SettingsGroup(title: l10n.safetyPrivacySafety, items: safety),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

/// ACCOUNT SETTINGS (Profile Experience redesign, 2026-12-10): a plain grouped list. Personal details (the Profile
/// Details panel), the app's settings (notifications, language, region), a link to Safety & privacy, and the account
/// itself (sign-in and sign-out, behind the same no-password explanation as before). Every row is an EXISTING
/// destination; nothing here is new behaviour, and a row whose callback is null is ABSENT, never inert. There is no
/// pause, last-active or AI switch: Twinnin does not implement them, so none is shown.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({
    required this.onBack,
    this.onPersonalDetails,
    this.onNotifications,
    this.onLanguage,
    this.languageLabel,
    this.onRegion,
    this.onSafetyPrivacy,
    this.onSignOut,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onPersonalDetails;
  final VoidCallback? onNotifications;
  final VoidCallback? onLanguage;
  final String? languageLabel;
  final VoidCallback? onRegion;
  final VoidCallback? onSafetyPrivacy;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final profile = <GroupItem>[
      if (onPersonalDetails != null)
        GroupItem(
          Icons.person_outline,
          l10n.accountSettingsPersonal,
          l10n.accountSettingsPersonalDetail,
          onPersonalDetails!,
        ),
    ];
    final app = <GroupItem>[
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
    ];
    final safety = <GroupItem>[
      if (onSafetyPrivacy != null)
        GroupItem(
          Icons.shield_outlined,
          l10n.youSafetyPrivacyCard,
          l10n.profileHubSafetyDetail,
          onSafetyPrivacy!,
        ),
    ];
    final account = <GroupItem>[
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
            const SizedBox(height: Space.s4),
            Semantics(
              header: true,
              child: TwinninText.displayM(l10n.profileHubAccountSettings),
            ),
            const SizedBox(height: Space.s5),
            if (profile.isNotEmpty)
              SettingsGroup(title: l10n.accountSettingsProfile, items: profile),
            if (app.isNotEmpty)
              SettingsGroup(title: l10n.accountSettingsApp, items: app),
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
      background: const TwinninChemistryBackground(
        variant: ChemistryVariant.safety,
      ),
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
    background: const TwinninChemistryBackground(
      variant: ChemistryVariant.safety,
    ),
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
