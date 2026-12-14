/// Functional completion (2026-11-25): the You tab's account surfaces (M1 AC-05, AC-07, AC-08,
/// AC-10, AC-14, SF-05, sign-out).
///
/// All are Class B Workshop surfaces built from the existing primitives — `ChoiceRow`, `Pill`,
/// `TwinninText`, the blocking-interstitial family — and none is a card, a bordered box or a
/// default Material form (rule 71).
///
/// **What the server decides, the screen reads:** the stored language, the comfort ceiling, the
/// region and the block list are all read back after every write, so a screen never shows a
/// value it did not witness (rule 6).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../app/account_scope.dart';
import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/account.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

/// Endonyms: a language is named in itself, in every locale, so someone who cannot read the
/// current language can still find their own.
const _endonyms = <String, String>{
  'en-CA': 'English (Canada)',
  'en-US': 'English (United States)',
  'fr-CA': 'Français (Canada)',
};

String languageEndonym(String tag) => _endonyms[tag] ?? tag;

/// Loads once, retries on request, and renders loading, failure and data distinctly. A failed read
/// is never shown as an empty or default value.
class _Loaded<T> extends StatefulWidget {
  const _Loaded({required this.load, required this.builder});

  final Future<Result<T>> Function() load;
  final Widget Function(
    BuildContext context,
    T value,
    void Function(Result<T>) replace,
  )
  builder;

  @override
  State<_Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<_Loaded<T>> {
  Result<T>? _result;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _result = null);
    final r = await widget.load();
    if (mounted) setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return switch (_result) {
      null => const SizedBox.shrink(),
      Failure<T>() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TwinninText.title(l10n.accountLoadFailed),
          const SizedBox(height: Space.s6),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(label: l10n.errorRetry, onPressed: _fetch),
          ),
        ],
      ),
      Ok<T>(:final value) => widget.builder(
        context,
        value,
        (r) => setState(() => _result = r is Ok<T> ? r : _result),
      ),
    };
  }
}

/// A You-tab row whose content could not be read (states audit, 2026-11-26). The same sentence and retry as every
/// account surface's failed load, on the same Workshop shell.
class LoadFailedScreen extends StatelessWidget {
  const LoadFailedScreen({
    required this.onBack,
    required this.onRetry,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return _Shell(
      onBack: onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            liveRegion: true,
            child: TwinninText.title(l10n.accountLoadFailed),
          ),
          const SizedBox(height: Space.s6),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(label: l10n.errorRetry, onPressed: onRetry),
          ),
        ],
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.onBack, required this.child});

  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) => TwinninScreen(
    background: const TwinninChemistryBackground(
      variant: ChemistryVariant.safety,
    ),
    surfaceClass: SurfaceClass.workshop,
    chrome: BackChrome(onBack: onBack),
    child: ContentColumn(child: child),
  );
}

/// An inline, polite failure line under a list after a write was refused. Announced, never colour
/// alone, and never `state.danger` for an ordinary refusal.
class _WriteFailed extends StatelessWidget {
  const _WriteFailed({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(top: Space.s4),
      child: TwinninText.body(text, ink: InkLevel.mid),
    ),
  );
}

// ================================================================ AC-07 Language

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({
    required this.client,
    required this.choice,
    required this.onBack,
    super.key,
  });

  final AccountClient client;
  final LocaleChoice choice;
  final VoidCallback onBack;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _choose(String tag) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    // The SERVER first: a language the server refused must not become the app's language, or
    // the prompts and notifications would arrive in the other one.
    final r = await widget.client.setLocale(tag);
    if (r is Ok<AccountSettings>) await widget.choice.choose(r.value.locale);
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = r is! Ok<AccountSettings>;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final current = widget.choice.effectiveTag;
    return _Shell(
      onBack: widget.onBack,
      child: ListView(
        children: [
          const SizedBox(height: Space.s6),
          TwinninText.displayL(l10n.languageTitle),
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.languageIntro, ink: InkLevel.mid),
          const SizedBox(height: Space.s8),
          for (final tag in shippingLocales)
            ChoiceRow(
              title: languageEndonym(tag),
              selected: tag == current,
              showMark: true,
              onTap: _busy || tag == current ? null : () => _choose(tag),
            ),
          if (_failed) _WriteFailed(text: l10n.languageFailed),
          const SizedBox(height: Space.s10),
        ],
      ),
    );
  }
}

// ================================================================ AC-05 Comfort

/// A comfort level's name (level names stay English by decision). Shared with Dating Preferences, which shows it.
String comfortLevelName(L10n l10n, ComfortLevel l) => switch (l) {
  ComfortLevel.icebreaker => l10n.comfortIcebreaker,
  ComfortLevel.romantic => l10n.comfortRomantic,
  ComfortLevel.flirty => l10n.comfortFlirty,
  ComfortLevel.chemistry => l10n.comfortChemistry,
};

class ComfortScreen extends StatefulWidget {
  const ComfortScreen({required this.client, required this.onBack, super.key});

  final AccountClient client;
  final VoidCallback onBack;

  @override
  State<ComfortScreen> createState() => _ComfortScreenState();
}

class _ComfortScreenState extends State<ComfortScreen> {
  bool _busy = false;
  bool _failed = false;

  static String levelName(L10n l10n, ComfortLevel l) =>
      comfortLevelName(l10n, l);

  static String levelDetail(L10n l10n, ComfortLevel l) => switch (l) {
    ComfortLevel.icebreaker => l10n.comfortIcebreakerDetail,
    ComfortLevel.romantic => l10n.comfortRomanticDetail,
    ComfortLevel.flirty => l10n.comfortFlirtyDetail,
    ComfortLevel.chemistry => l10n.comfortChemistryDetail,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return _Shell(
      onBack: widget.onBack,
      child: _Loaded<AccountSettings>(
        load: widget.client.settings,
        builder: (context, settings, replace) => ListView(
          children: [
            const SizedBox(height: Space.s6),
            TwinninText.displayL(l10n.comfortTitle),
            const SizedBox(height: Space.s2),
            TwinninText.body(l10n.comfortIntro, ink: InkLevel.mid),
            const SizedBox(height: Space.s8),
            for (final level in ComfortLevel.values)
              ChoiceRow(
                title: levelName(l10n, level),
                detail: levelDetail(l10n, level),
                selected: level == settings.comfort,
                showMark: true,
                onTap: _busy || level == settings.comfort
                    ? null
                    : () async {
                        setState(() {
                          _busy = true;
                          _failed = false;
                        });
                        final r = await widget.client.setComfort(level);
                        replace(r);
                        if (mounted) {
                          setState(() {
                            _busy = false;
                            _failed = r is! Ok<AccountSettings>;
                          });
                        }
                      },
              ),
            if (_failed) _WriteFailed(text: l10n.comfortFailed),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

// ================================================================ AC-10 Region status

class RegionScreen extends StatelessWidget {
  const RegionScreen({
    required this.client,
    required this.onBack,
    this.onHelp,
    super.key,
  });

  final AccountClient client;
  final VoidCallback onBack;

  /// AC-13. Changing a region is a request to support: it is a jurisdiction re-resolution with its
  /// own rules (AC-11), never a picker on this screen.
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return _Shell(
      onBack: onBack,
      child: _Loaded<AccountSettings>(
        load: client.settings,
        builder: (context, s, _) => ListView(
          children: [
            const SizedBox(height: Space.s6),
            TwinninText.displayL(l10n.regionTitle),
            const SizedBox(height: Space.s4),
            TwinninText.title(s.jurisdictionName(lang)),
            const SizedBox(height: Space.s2),
            TwinninText.body(l10n.regionBody, ink: InkLevel.mid),
            const SizedBox(height: Space.s8),
            if (onHelp != null)
              ChoiceRow(
                title: l10n.regionChangeRow,
                detail: l10n.regionChangeDetail,
                onTap: onHelp,
              ),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

// ================================================================ SF-05 Blocked accounts

class BlockedAccountsScreen extends StatelessWidget {
  const BlockedAccountsScreen({
    required this.client,
    required this.onBack,
    super.key,
  });

  final AccountClient client;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return _Shell(
      onBack: onBack,
      child: _Loaded<List<BlockedAccount>>(
        load: client.blocks,
        builder: (context, blocks, replace) => ListView(
          children: [
            const SizedBox(height: Space.s6),
            TwinninText.displayL(l10n.blockedTitle),
            const SizedBox(height: Space.s2),
            TwinninText.body(l10n.blockedIntro, ink: InkLevel.mid),
            const SizedBox(height: Space.s8),
            if (blocks.isEmpty)
              TwinninText.body(l10n.blockedEmpty, ink: InkLevel.mid),
            for (final b in blocks)
              ChoiceRow(
                title: b.displayName ?? l10n.blockedUnknownName,
                detail: l10n.blockedUnblockAction,
                onTap: () => _confirm(context, b, () async {
                  final r = await client.unblock(b.userId);
                  if (r is Ok<void>) replace(await client.blocks());
                }),
              ),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }

  void _confirm(
    BuildContext context,
    BlockedAccount b,
    Future<void> Function() unblock,
  ) {
    final l10n = L10n.of(context);
    final name = b.displayName ?? l10n.blockedUnknownName;
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.lock_open,
          headline: l10n.unblockConfirmHeadline(name),
          body: l10n.unblockConfirmBody,
          routes: [
            InterstitialRoute(
              label: l10n.unblockConfirmAction,
              onSelected: () {
                Navigator.of(routeContext).pop();
                unblock();
              },
            ),
            InterstitialRoute(
              label: l10n.blockConfirmCancel,
              onSelected: () => Navigator.of(routeContext).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ AC-08 / AC-14 Privacy and your data

/// What a data-rights request asks for. The request itself is a Help `data_rights` case (M10-D /
/// M11-B): the execution switches stay OFF until counsel's decisions, so this screen offers to
/// REQUEST, never to perform (SY-12 / SF-09 wording, M11-F §12).
enum DataRequest { export, deletion }

class PrivacyDataScreen extends StatelessWidget {
  const PrivacyDataScreen({
    required this.onBack,
    required this.onRequest,
    super.key,
  });

  final VoidCallback onBack;
  final void Function(DataRequest request) onRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return _Shell(
      onBack: onBack,
      child: ListView(
        children: [
          const SizedBox(height: Space.s6),
          TwinninText.displayL(l10n.privacyTitle),
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.privacyIntro, ink: InkLevel.mid),
          const SizedBox(height: Space.s8),
          ChoiceRow(
            title: l10n.privacyExportRow,
            detail: l10n.privacyExportDetail,
            onTap: () => onRequest(DataRequest.export),
          ),
          ChoiceRow(
            title: l10n.privacyDeleteRow,
            detail: l10n.privacyDeleteDetail,
            onTap: () => onRequest(DataRequest.deletion),
          ),
          const SizedBox(height: Space.s10),
        ],
      ),
    );
  }
}

// ================================================================ Sign out

/// Asks once, then signs out. Severity 2: a decision, never a warning.
void confirmSignOut(BuildContext context, Future<void> Function() signOut) {
  final l10n = L10n.of(context);
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (routeContext, _, _) => BlockingInterstitial(
        severity: Severity.actionRequired,
        glyph: Icons.logout,
        headline: l10n.signOutHeadline,
        body: l10n.signOutBody,
        routes: [
          InterstitialRoute(
            label: l10n.signOutAction,
            onSelected: () {
              Navigator.of(routeContext).pop();
              signOut();
            },
          ),
          InterstitialRoute(
            label: l10n.blockConfirmCancel,
            onSelected: () => Navigator.of(routeContext).pop(),
          ),
        ],
      ),
    ),
  );
}
