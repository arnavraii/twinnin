/// PHOTO VERIFICATION — CR-085 (owner, 2026-12-11). The person's side of video selfie verification, built DISABLED.
///
/// Every state comes from the SERVER (rule 6). The screen never decides availability, consent, the prompts or the
/// outcome. It shows them:
///   * closed (as shipped): "Not available yet" — never a negative, nothing missing (rules 64, CR-027 §2.6);
///   * consent: TWO SEPARATE choices, both offered as in production (CR-086). "Use my video to verify this account"
///     is required to continue; "Allow Twinnin to use my approved capture to improve its verification models" is
///     OPTIONAL, UNCHECKED by default and never a condition. Recording that consent collects nothing by itself:
///     collection needs every legal key on the server (none is recorded). The reward is described beside it.
///     REDESIGN (owner, 2026-12-12): the main screen is one sentence, the two choices and Continue; every disclosure
///     that used to sit on it is kept unchanged in two sheets — "How verification works" and "How will my data be
///     used?". Continue depends on the REQUIRED choice only;
///   * capture (CR-086): the IN-APP CAMERA — an automatic selfie, then the guided video ([GuidedCaptureScreen]);
///     then "Capture complete — checking your video" while both parts are sent;
///   * pending, verified ("says nothing about your age or identity", rule 64), rejected (the reason as a sentence);
///   * withdrawal: always offered while a consent is live, confirmed once, never blocked (rule 57).
library;

import 'dart:async';

import 'package:flutter/material.dart' show Icons, showModalBottomSheet;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/brand_gold.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/result.dart';
import '../../domain/verification.dart';
import '../../l10n/app_localizations.dart';
import 'capture_backend.dart';
import 'guided_capture_screen.dart';

/// Runs the in-app capture for one attempt; null when the person backs out.
typedef CaptureFlow =
    Future<GuidedCaptureResult?> Function(
      BuildContext context,
      VerificationAttempt attempt,
    );

/// The real capture: the device camera and on-device guidance ([CameraCaptureBackend]).
Future<GuidedCaptureResult?> cameraCaptureFlow(
  BuildContext context,
  VerificationAttempt attempt,
) => Navigator.of(context).push<GuidedCaptureResult>(
  PageRouteBuilder<GuidedCaptureResult>(
    pageBuilder: (routeContext, _, _) => GuidedCaptureScreen(
      backend: CameraCaptureBackend(),
      prompts: attempt.prompts,
      onCancel: () => Navigator.of(routeContext).pop(),
      onCaptured: (r) => Navigator.of(routeContext).pop(r),
    ),
  ),
);

enum _Phase { loading, consent, sending }

class VideoVerificationScreen extends StatefulWidget {
  const VideoVerificationScreen({
    required this.client,
    required this.onBack,
    this.captureFlow = cameraCaptureFlow,
    super.key,
  });

  final VerificationClient client;
  final CaptureFlow captureFlow;
  final VoidCallback onBack;

  @override
  State<VideoVerificationScreen> createState() =>
      _VideoVerificationScreenState();
}

class _VideoVerificationScreenState extends State<VideoVerificationScreen> {
  VerificationStatus? _status;
  _Phase _phase = _Phase.loading;
  bool _videoChecked = false;
  bool _trainingChecked = false; // UNCHECKED by default — always
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _load() async {
    final r = await widget.client.status();
    if (!mounted) return;
    setState(() {
      _status = r is Ok<VerificationStatus>
          ? r.value
          : VerificationStatus.closed;
      _phase = _Phase.consent;
      if (r is! Ok<VerificationStatus>) {
        _message = L10n.of(context).verifyFailed;
      }
    });
  }

  String _failure(Result<Object?> r) {
    final l10n = L10n.of(context);
    final code = r is Failure<Object?> ? r.failure.code : '';
    return switch (code) {
      'no_approved_photo' => l10n.verifyNoPhoto,
      'too_many_attempts' => l10n.verifyTooMany,
      _ => l10n.verifyFailed,
    };
  }

  Future<void> _continue() async {
    final s = _status!;
    setState(() {
      _busy = true;
      _message = null;
    });
    if (!s.videoConsent) {
      final r = await widget.client.consent(
        VerificationConsent.video,
        s.videoNoticeVersion ?? 0,
      );
      if (r is! Ok) return _fail(r);
    }
    if (_trainingChecked && s.trainingOffered && !s.trainingConsent) {
      final r = await widget.client.consent(
        VerificationConsent.training,
        s.trainingNoticeVersion ?? 0,
      );
      if (r is! Ok) return _fail(r);
    }
    final a = await widget.client.start();
    if (!mounted) return;
    if (a is! Ok<VerificationAttempt>) return _fail(a);
    setState(() => _busy = false);
    // THE CAMERA: an automatic selfie, then the guided video.
    final captured = await widget.captureFlow(context, a.value);
    if (!mounted || captured == null) return;
    setState(() => _phase = _Phase.sending);
    final r = await widget.client.submit(
      a.value.id,
      VerificationParts(
        selfie: captured.selfie.bytes,
        selfieType: captured.selfie.contentType,
        video: captured.video.bytes,
        videoType: captured.video.contentType,
        meta: captured.meta,
      ),
    );
    if (!mounted) return;
    if (r is! Ok) {
      setState(() {
        _phase = _Phase.consent;
        _message = _failure(r);
      });
      return;
    }
    await _load();
  }

  void _fail(Result<Object?> r) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = _failure(r);
    });
  }

  Future<void> _withdraw(VerificationConsent kind) async {
    final l10n = L10n.of(context);
    final ok = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.undo,
          headline: l10n.verifyWithdrawHeadline,
          body: l10n.verifyWithdrawBody,
          routes: [
            InterstitialRoute(
              label: l10n.verifyWithdrawAction,
              onSelected: () => Navigator.of(routeContext).pop(true),
            ),
            InterstitialRoute(
              label: l10n.blockConfirmCancel,
              onSelected: () => Navigator.of(routeContext).pop(false),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final r = await widget.client.withdraw(kind);
    if (!mounted) return;
    setState(
      () => _message = r is Ok ? l10n.verifyWithdrawn : l10n.verifyFailed,
    );
    await _load();
  }

  /// 0144: the DEV-only test reset, confirmed once.
  Future<void> _erase() async {
    final l10n = L10n.of(context);
    final ok = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.delete_outline,
          headline: l10n.verifyDevEraseHeadline,
          body: l10n.verifyDevEraseBody,
          routes: [
            InterstitialRoute(
              label: l10n.verifyDevEraseAction,
              onSelected: () => Navigator.of(routeContext).pop(true),
            ),
            InterstitialRoute(
              label: l10n.blockConfirmCancel,
              onSelected: () => Navigator.of(routeContext).pop(false),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final r = await widget.client.devErase();
    if (!mounted) return;
    setState(() {
      _videoChecked = false;
      _trainingChecked = false;
      _message = r is Ok ? l10n.verifyDevErased : l10n.verifyFailed;
    });
    await _load();
  }

  Future<void> _redeem() async {
    final l10n = L10n.of(context);
    final r = await widget.client.redeemReward();
    if (!mounted) return;
    setState(() {
      _message = r is Ok<DateTime>
          ? l10n.verifyRewardRedeemed(
              '${r.value.year}-${r.value.month.toString().padLeft(2, '0')}-${r.value.day.toString().padLeft(2, '0')}',
            )
          : l10n.verifyFailed;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final s = _status;
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: widget.onBack),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s4),
            Semantics(
              header: true,
              child: TwinninText.displayM(l10n.verifyTitle),
            ),
            const SizedBox(height: Space.s4),
            if (_message case final m?) ...[
              Semantics(
                liveRegion: true,
                child: BrandText(
                  m,
                  TypeScale.body,
                  BrandGold.light,
                  key: const ValueKey('verify-message'),
                ),
              ),
              const SizedBox(height: Space.s3),
            ],
            if (s == null || _phase == _Phase.loading)
              const SizedBox.shrink()
            else
              ..._body(context, s),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, VerificationStatus s) {
    final l10n = L10n.of(context);
    // 0144: the DEV-only erase, offered only where the SERVER says it exists and there is something to erase.
    final erase =
        s.devErase &&
            (s.capturesKept > 0 ||
                s.videoConsent ||
                s.trainingConsent ||
                s.state != VerificationState.none)
        ? BrandButton(
            key: const ValueKey('verify-dev-erase'),
            label: L10n.of(context).verifyDevErase,
            kind: BrandButtonKind.outline,
            leading: const Icon(
              Icons.delete_outline,
              size: 20,
              color: BrandGold.light,
            ),
            onPressed: _erase,
          )
        : null;
    final withdraw = [
      if (s.trainingConsent)
        BrandButton(
          key: const ValueKey('verify-withdraw-training'),
          label: l10n.verifyWithdrawTraining,
          kind: BrandButtonKind.outline,
          onPressed: () => _withdraw(VerificationConsent.training),
        ),
      if (s.trainingConsent && s.videoConsent) const SizedBox(height: Space.s3),
      if (s.videoConsent)
        BrandButton(
          key: const ValueKey('verify-withdraw-video'),
          label: l10n.verifyWithdrawVideo,
          kind: BrandButtonKind.outline,
          onPressed: () => _withdraw(VerificationConsent.video),
        ),
      if (erase != null) ...[const SizedBox(height: Space.s3), erase],
    ];

    if (_phase == _Phase.sending) {
      return [
        _Panel(
          key: const ValueKey('verify-sending'),
          icon: Icons.cloud_upload_outlined,
          title: l10n.capComplete,
          body: l10n.capCompleteBody,
        ),
      ];
    }

    // CR-087: what is kept of the person's own captures, and whether they allow it for AI training — said plainly.
    final kept = s.capturesKept == 0
        ? null
        : BrandText(
            s.capturesTrainingAllowed > 0
                ? l10n.verifyKeptAllowed
                : l10n.verifyKeptNotAllowed,
            TypeScale.caption,
            BrandGold.textSecondary,
            key: const ValueKey('verify-kept'),
          );
    if (s.photoVerified) {
      return [
        ?kept,
        if (kept != null) const SizedBox(height: Space.s3),
        _Panel(
          icon: Icons.verified_user_outlined,
          title: l10n.verifyVerifiedTitle,
          body: l10n.verifyVerifiedBody,
        ),
        if (s.reward == 'eligible' && s.rewardAvailable) ...[
          const SizedBox(height: Space.s4),
          BrandButton(
            key: const ValueKey('verify-redeem'),
            label: l10n.verifyRewardRedeem,
            onPressed: _redeem,
          ),
        ],
        const SizedBox(height: Space.s6),
        ...withdraw,
      ];
    }
    if (s.pending) {
      return [
        ?kept,
        if (kept != null) const SizedBox(height: Space.s3),
        _Panel(
          icon: Icons.hourglass_empty,
          title: l10n.verifyPendingTitle,
          body: l10n.verifyPendingBody,
        ),
        const SizedBox(height: Space.s6),
        ...withdraw,
      ];
    }
    if (!s.videoAvailable) {
      return [
        _Panel(
          icon: Icons.info_outline,
          title: l10n.verifyNotAvailableTitle,
          body: l10n.verifyNotAvailableBody,
        ),
        if (withdraw.isNotEmpty) ...[
          const SizedBox(height: Space.s6),
          ...withdraw,
        ],
      ];
    }
    return [
      if (s.state == VerificationState.rejected) ...[
        _Panel(
          icon: Icons.refresh,
          title: l10n.verifyRejectedTitle,
          body: switch (s.rejectReason) {
            'face_not_visible' => l10n.verifyReasonFaceNotVisible,
            'not_matching' => l10n.verifyReasonNotMatching,
            'prompts_not_followed' => l10n.verifyReasonPromptsNotFollowed,
            'poor_quality' => l10n.verifyReasonPoorQuality,
            _ => l10n.verifyReasonOther,
          },
        ),
        const SizedBox(height: Space.s5),
      ],
      // THE MAIN SCREEN IS SHORT (owner, 2026-12-12): one sentence, two choices, Continue. Every disclosure that was
      // here is kept, word for word, behind "How verification works" and "How will my data be used?".
      BrandText(
        l10n.verifyIntroTitle,
        TypeScale.title.copyWith(fontWeight: FontWeight.w600),
        BrandGold.textPrimary,
        header: true,
      ),
      const SizedBox(height: Space.s2),
      BrandText(l10n.verifyIntroShort, TypeScale.body, BrandGold.textSecondary),
      const SizedBox(height: Space.s4),
      // THE REQUIRED CHOICE. Already given: shown ticked, as it is.
      _ConsentCheck(
        key: const ValueKey('consent-video'),
        label: l10n.verifyConsentVideo,
        note: l10n.verifyRequired,
        checked: s.videoConsent || _videoChecked,
        onChanged: s.videoConsent
            ? null
            : (v) => setState(() => _videoChecked = v),
      ),
      _Disclosure(
        key: const ValueKey('disclosure-video'),
        label: l10n.verifyHowItWorks,
        onTap: () => _sheet(
          context,
          l10n.verifyHowItWorks,
          [
            l10n.verifyIntroBody,
            l10n.verifyWhatTitle,
            l10n.verifyWhatBody,
            l10n.verifyBiometricNote,
            l10n.verifyWithdrawNote,
          ],
          headings: {1},
        ),
      ),
      // THE OPTIONAL CHOICE: its own section, unchecked, never a condition of Continue.
      if (s.trainingOffered || s.trainingConsent) ...[
        const SizedBox(height: Space.s4),
        const _Rule(),
        const SizedBox(height: Space.s4),
        BrandText(
          l10n.verifyTrainingSection,
          TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
          BrandGold.textPrimary,
          header: true,
        ),
        const SizedBox(height: Space.s2),
        _ConsentCheck(
          key: const ValueKey('consent-training'),
          label: l10n.verifyConsentTrainingShort,
          checked: s.trainingConsent || _trainingChecked,
          onChanged: s.trainingConsent
              ? null
              : (v) => setState(() => _trainingChecked = v),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 26 + Space.s3),
          child: BrandText(
            l10n.verifyTrainingOptional,
            TypeScale.caption,
            BrandGold.textSecondary,
            key: const ValueKey('reward-note'),
          ),
        ),
        _Disclosure(
          key: const ValueKey('disclosure-training'),
          label: l10n.verifyHowDataUsed,
          onTap: () => _sheet(context, l10n.verifyHowDataUsed, [
            l10n.verifyTrainingBody,
            l10n.verifyTrainingRetention,
            l10n.verifyRewardNote,
          ]),
        ),
      ],
      const SizedBox(height: Space.s6),
      BrandButton(
        key: const ValueKey('verify-continue'),
        label: l10n.verifyContinue,
        onPressed: _busy || !(s.videoConsent || _videoChecked)
            ? null
            : _continue,
      ),
      if (withdraw.isNotEmpty) ...[
        const SizedBox(height: Space.s6),
        ...withdraw,
      ],
    ];
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: BrandGold.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandGold.cardEdge),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 26, color: BrandGold.light)),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrandText(
                  title,
                  TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.textPrimary,
                ),
                const SizedBox(height: Space.s1),
                BrandText(body, TypeScale.body, BrandGold.textSecondary),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The hairline between the required and the optional section (a real edge: two separate decisions).
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: BrandGold.cardEdge);
}

/// "How verification works ›" — a quiet link that opens the full disclosure in a sheet.
class _Disclosure extends StatelessWidget {
  const _Disclosure({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const SizedBox(width: 26 + Space.s3),
            Flexible(
              child: BrandText(
                label,
                TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                BrandGold.light,
              ),
            ),
            const SizedBox(width: Space.s1),
            const Icon(Icons.chevron_right, size: 20, color: BrandGold.light),
          ],
        ),
      ),
    ),
  );
}

/// The full disclosure, in an OPAQUE sheet (rule 27). Closing it returns to the screen exactly as it was: the
/// choices live in the screen's state, never in the sheet.
Future<void> _sheet(
  BuildContext context,
  String title,
  List<String> paragraphs, {
  Set<int> headings = const {},
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0x00000000),
  barrierColor: BrandGold.veil,
  builder: (sheet) => Container(
    key: const ValueKey('verify-sheet'),
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(sheet).height * 0.85,
    ),
    decoration: const BoxDecoration(
      color: BrandGold.charcoal,
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      border: Border(top: BorderSide(color: BrandGold.cardEdge)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: Space.s2),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: BrandGold.champagneMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s5,
              Space.s3,
              Space.s2,
              Space.s1,
            ),
            child: Row(
              children: [
                Expanded(
                  child: BrandText(
                    title,
                    TypeScale.title,
                    BrandGold.ivory,
                    header: true,
                  ),
                ),
                Semantics(
                  button: true,
                  child: BrandTap(
                    key: const ValueKey('verify-sheet-done'),
                    radius: BorderRadius.circular(20),
                    onTap: () => Navigator.of(sheet).pop(),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 48,
                        minWidth: 48,
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: Space.s2),
                      child: BrandText(
                        L10n.of(sheet).editStoryDone,
                        TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                        BrandGold.light,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                Space.s5,
                Space.s2,
                Space.s5,
                Space.s6,
              ),
              children: [
                for (final (i, p) in paragraphs.indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: headings.contains(i) ? Space.s1 : Space.s4,
                    ),
                    child: headings.contains(i)
                        ? BrandText(
                            p,
                            TypeScale.label.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            BrandGold.light,
                            header: true,
                          )
                        : BrandText(p, TypeScale.body, BrandGold.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

/// A consent choice: a box that is ticked or not (shape and mark, never colour alone), the sentence, and a 48 dp
/// target. One semantic node: "checked" or not, and its label.
class _ConsentCheck extends StatelessWidget {
  const _ConsentCheck({
    required this.label,
    required this.checked,
    required this.onChanged,
    this.note,
    super.key,
  });

  final String label;
  final String? note;
  final bool checked;

  /// Null when the consent is already recorded: shown ticked, as it is; withdrawing is its own button.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: checked,
    enabled: onChanged != null,
    label: note == null ? label : '$label. $note',
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(12),
      onTap: onChanged == null ? null : () => onChanged!(!checked),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: checked ? BrandGold.mid : BrandGold.card,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: checked ? BrandGold.light : BrandGold.ring,
                    width: 1.5,
                  ),
                ),
                child: checked
                    ? const Icon(Icons.check, size: 20, color: BrandGold.onGold)
                    : null,
              ),
              const SizedBox(width: Space.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrandText(label, TypeScale.body, BrandGold.textPrimary),
                    if (note != null)
                      BrandText(note!, TypeScale.caption, BrandGold.light),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
