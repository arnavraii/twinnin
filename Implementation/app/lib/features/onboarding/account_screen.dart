/// ON-05 / ON-06 — account verification. **Promoted by CR-027** (UX amendment
/// §2.5).
///
/// This was presented as the fallback for users who could not or would not scan.
/// **It is now the primary path**, so the framing changed with it: no "instead",
/// no "alternatively", no implication that the user has opted out of something
/// better. The copy reads as the ordinary way in, because it is.
///
/// **SIGN-IN METHODS (owner, 2026-12-02):** Google (Gmail) or a phone number on Android; Sign in with Apple
/// ADDITIONALLY on iOS only. The email-code option is no longer offered on this screen (the server path still
/// exists; nothing is removed from the backend). The providers come first, then the phone number with its code.
///
/// It also states plainly that this is **separate from age** — concept 2 and
/// concept 1 are independent in both directions, and leaving a user to assume
/// otherwise is how five concepts collapse into one badge (rule 64).
library;

import '../../design/tokens/colours.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import 'jurisdiction_screen.dart' show CountryFlag;

import '../../design/surface.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';

class AccountContactScreen extends StatefulWidget {
  const AccountContactScreen({
    required this.onSend,
    this.onGoogle,
    this.onApple,
    this.onBack,
    this.busy = false,
    this.country,
    super.key,
  });

  /// Receives the number as `+1` and its digits (E.164): Canada and the United States share calling code 1.
  final void Function(String contact) onSend;

  /// Google sign-in. Null where the platform cannot perform the browser
  /// hand-off — the affordance is then **absent**, not disabled: a control that
  /// can never work is not a state, it is a lie about what this build can do.
  final VoidCallback? onGoogle;

  /// Sign in with Apple — iOS ONLY, and only once the provider is configured; the router decides. Null means the
  /// button is ABSENT (every Android build, and iOS until Apple is set up).
  final VoidCallback? onApple;

  /// Back to the previous onboarding step. Nothing is established here until a
  /// code is confirmed, so leaving costs the user nothing.
  final VoidCallback? onBack;

  final bool busy;

  /// `CA` or `US`: the country the person chose on the previous step, shown as the phone field's flag. Display only —
  /// both share +1, so there is nothing to choose and no dropdown is drawn.
  final String? country;

  @override
  State<AccountContactScreen> createState() => _AccountContactScreenState();
}

/// The phone number as E.164 for the +1 countries: digits only; a leading 1 the person typed is the calling code, not
/// part of the ten-digit number. Null until it is ten digits.
String? phoneE164(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 11 && digits.startsWith('1')) {
    digits = digits.substring(1);
  }
  return digits.length == 10 ? '+1$digits' : null;
}

class _AccountContactScreenState extends State<AccountContactScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final number = phoneE164(_controller.text);

    // The owner's mockup (2026-12-03): the black-and-gold frame with ruby waves, the logo header, a two-tone title,
    // the provider(s), "or", the phone number with its flag and +1, and the screen's ONE gold fill, "Send me a code".
    return BrandFrame(
      scene: TheatreScene.opening, // CHEMISTRY THEATRE (2026-12-05)
      field: ChemistryVariant
          .onboarding, // CHEMISTRY FIELD (2026-12-06): the start of the path
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: Space.s6),
        children: [
          BrandLogoHeader(onBack: widget.onBack),
          const SizedBox(height: Space.s10),
          // CHEMISTRY THEATRE (2026-12-05): "Start your story." / "Choose a secure way to continue."
          BrandTwoToneTitle(l10n.authStartTitle, goldWords: 1),
          const SizedBox(height: Space.s2),
          BrandText(
            l10n.authStartSubtitle,
            TypeScale.bodyL,
            BrandGold.textPrimary,
            align: TextAlign.center,
          ),
          const SizedBox(height: Space.s3),
          // Concept 2 is not concept 1, said where the person is deciding (rule 64): the body says it for every way in.
          BrandText(
            l10n.accountBody,
            TypeScale.body,
            BrandGold.textSecondary,
            align: TextAlign.center,
          ),
          const SizedBox(height: Space.s8),

          // THE PROVIDERS FIRST, never filled gold. Google's mark is its official file (owner approved the download,
          // 2026-12-03); Apple's is not added until Sign in with Apple exists.
          // THE PROVIDERS FIRST, as elegant horizontal rows (spec §3) — never filled gold. Google's mark is its official
          // file (owner approved the download, 2026-12-03); Apple's is not added until Sign in with Apple exists.
          if (widget.onGoogle != null)
            _MethodRow(
              label: l10n.accountGoogle,
              onTap: widget.busy ? null : widget.onGoogle,
              leading: const Image(
                image: AssetImage('assets/images/icons/google/google_g.png'),
                width: 24,
                height: 24,
              ),
            ),
          if (widget.onApple != null)
            _MethodRow(
              label: l10n.accountApple,
              onTap: widget.busy ? null : widget.onApple,
              leading: const Icon(
                Icons.apple,
                size: 26,
                color: BrandGold.textPrimary,
              ),
            ),
          if (widget.onGoogle != null || widget.onApple != null) ...[
            const SizedBox(height: Space.s3),
            _OrDivider(l10n.accountOrDivider),
            const SizedBox(height: Space.s6),
          ],

          // THE PHONE NUMBER. The only code-based way in on this screen.
          Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.phone_in_talk_outlined,
                  size: 20,
                  color: BrandGold.mid,
                ),
              ),
              const SizedBox(width: Space.s2),
              BrandText(
                l10n.accountPhoneLabel,
                TypeScale.label,
                BrandGold.textPrimary,
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          _PhoneField(
            controller: _controller,
            focusNode: _focus,
            semanticLabel: l10n.accountPhoneFieldLabel,
            hint: l10n.accountPhoneFieldLabel,
            flag: CountryFlag.of(widget.country),
          ),
          const SizedBox(height: Space.s3),
          // A private key into Twinnin: the lock and the verification note.
          Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: BrandGold.champagneSolid,
                ),
              ),
              const SizedBox(width: Space.s2),
              Expanded(
                child: BrandText(
                  l10n.authPhonePrivate,
                  TypeScale.caption,
                  BrandGold.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          BrandButton(
            label: l10n.accountSendCode,
            onPressed: number != null && !widget.busy
                ? () => widget.onSend(number)
                : null,
          ),
          const SizedBox(height: Space.s14),
        ],
      ),
    );
  }
}

/// One way in, as an editorial row: the mark, the words, a quiet chevron, a hairline beneath. 56 dp tall.
class _MethodRow extends StatelessWidget {
  const _MethodRow({
    required this.label,
    required this.onTap,
    required this.leading,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget leading;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: BrandGold.cardEdge)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: Space.s2),
        child: Row(
          children: [
            SizedBox(width: 32, child: Center(child: leading)),
            const SizedBox(width: Space.s4),
            Expanded(
              child: BrandText(label, TypeScale.bodyL, BrandGold.textPrimary),
            ),
            const Icon(Icons.chevron_right, color: BrandGold.mid),
          ],
        ),
      ),
    ),
  );
}

/// "or" between two hairlines.
class _OrDivider extends StatelessWidget {
  const _OrDivider(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: ExcludeSemantics(
          child: ColoredBox(color: BrandGold.edge, child: SizedBox(height: 1)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s4),
        child: BrandText(text, TypeScale.body, BrandGold.textPrimary),
      ),
      const Expanded(
        child: ExcludeSemantics(
          child: ColoredBox(color: BrandGold.edge, child: SizedBox(height: 1)),
        ),
      ),
    ],
  );
}

/// The phone field: the chosen country's flag and a fixed "+1", then the number. A gold edge all round.
class _PhoneField extends StatelessWidget {
  const _PhoneField({
    required this.controller,
    required this.focusNode,
    required this.semanticLabel,
    required this.hint,
    required this.flag,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String semanticLabel;
  final String hint;
  final Widget? flag;

  @override
  Widget build(BuildContext context) {
    final style = DynamicType.resolve(
      TypeScale.bodyL.copyWith(color: BrandGold.textPrimary),
      scaler: MediaQuery.textScalerOf(context),
    );
    return Semantics(
      textField: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: focusNode.requestFocus,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              color: BrandGold.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                side: BorderSide(color: BrandGold.providerEdge),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s4,
                vertical: Space.s3,
              ),
              child: Row(
                children: [
                  if (flag != null) ...[flag!, const SizedBox(width: Space.s3)],
                  ExcludeSemantics(
                    child: Text(
                      '+1',
                      textScaler: TextScaler.noScaling,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Stack(
                      children: [
                        if (controller.text.isEmpty)
                          ExcludeSemantics(
                            child: Text(
                              hint,
                              textScaler: TextScaler.noScaling,
                              style: style.copyWith(
                                color: BrandGold.textSecondary,
                              ),
                            ),
                          ),
                        EditableText(
                          controller: controller,
                          focusNode: focusNode,
                          style: style,
                          textScaler: TextScaler.noScaling,
                          keyboardType: TextInputType.phone,
                          cursorColor: BrandGold.light,
                          backgroundCursorColor: BrandGold.edge,
                          selectionColor: BrandGold.mid.withValues(alpha: 0.3),
                          autocorrect: false,
                          enableSuggestions: false,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9 ()+\-]'),
                            ),
                            LengthLimitingTextInputFormatter(16),
                          ],
                        ),
                      ],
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

/// A single-line editable on a lit plane with a hairline baseline.
///
/// Shared by the contact and code screens. It is a primitive implementing the
/// design system, not a generic form field: it carries no floating label, no
/// Material underline animation and no filled container — those are the default
/// form layout rule 71 excludes.
class TextLine extends StatelessWidget {
  const TextLine({
    required this.controller,
    required this.focusNode,
    required this.semanticLabel,
    this.keyboardType,
    this.inputFormatters,
    this.align = TextAlign.start,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// What this field is, announced. **Required**, because a text field with no
  /// label is read out as just "edit box" — the visible caption above it is a
  /// separate node that a screen reader may or may not reach first, and on a
  /// form of two fields that is the difference between usable and guesswork
  /// (Milestones 6: accessibility for every surface).
  ///
  /// It also makes the field FINDABLE. The device harness could previously see
  /// only labels and buttons, never the field between them, so it aimed at a
  /// fraction of the gap and hoped — which silently missed on the
  /// verification-code screen and reported itself as a refused code.
  final String semanticLabel;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Semantics(
      textField: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: focusNode.requestFocus,
        child: Container(
          // CR-031. An input plane is its own hit target: the semantic node here
          // is the editable, so there is nothing to enlarge around it. This is
          // the one kind of control whose painted height grows, 44 -> 48.
          height: Layout.hitTarget,
          padding: const EdgeInsets.symmetric(horizontal: Space.s4),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: surface.raised,
            borderRadius: Shapes.mediaInset,
            // CR-065 app-wide: on dark, a thin gold edge all round (the brand's input treatment).
            border: surface.isDark
                ? Border.all(color: BrandGold.edge)
                : Border(bottom: BorderSide(color: surface.hairline)),
          ),
          child: EditableText(
            controller: controller,
            focusNode: focusNode,
            style: TypeScale.bodyL.copyWith(color: surface.inkHi),
            cursorColor: surface.action,
            backgroundCursorColor: surface.hairline,
            textAlign: align,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            selectionColor: surface.action.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }
}

class AccountCodeScreen extends StatefulWidget {
  const AccountCodeScreen({
    required this.contact,
    required this.onConfirm,
    required this.onResend,
    this.onBack,
    this.busy = false,
    this.invalid = false,
    super.key,
  });

  /// Back to the contact entry, to correct a mistyped address or number. This
  /// one matters: without it a typo strands the user on a code they can never
  /// receive.
  final VoidCallback? onBack;

  final String contact;
  final void Function(String code) onConfirm;
  final VoidCallback onResend;
  final bool busy;
  final bool invalid;

  @override
  State<AccountCodeScreen> createState() => _AccountCodeScreenState();
}

/// The range Supabase permits for an emailed or texted one-time code. The
/// project decides which length it issues; the client accepts any of them.
const _minCodeLength = 6;
const _maxCodeLength = 10;

class _AccountCodeScreenState extends State<AccountCodeScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // The LENGTH IS THE SERVER'S, not ours. This screen required exactly six
    // digits while the hosted project issues EIGHT, so the field physically
    // refused the last two characters of every real code and the Confirm
    // control never enabled — email sign-in could not be completed on a device
    // no matter what arrived in the inbox. It was invisible because the hosted
    // harness mints tokens through the service-role admin path and never types
    // a code.
    //
    // Supabase's OTP length is project configuration (6-10). A client that
    // hardcodes one of those values is asserting a server fact it does not own
    // (rules 6, 71), so this accepts the whole permitted range instead.
    final length = _controller.text.length;
    final complete = length >= _minCodeLength && length <= _maxCodeLength;

    // CHEMISTRY THEATRE (2026-12-05): complete the connection — six faint gold points, one lit per digit entered.
    // The code's LENGTH stays the server's (6-10): the points are decoration, never a cell count the field enforces.
    final phone = widget.contact.startsWith('+');
    return BrandStepScreen(
      title: phone ? l10n.authCodeTitle : l10n.accountCodeHeadline,
      goldWords: 2,
      intro: l10n.accountCodeSentTo(widget.contact),
      onBack: widget.onBack,
      scene: TheatreScene.points,
      pathProgress: 0.1,
      sceneLit: length.clamp(0, 6),
      action: BrandButton(
        label: l10n.accountCodeConfirm,
        onPressed: complete && !widget.busy
            ? () => widget.onConfirm(_controller.text)
            : null,
      ),
      children: [
        // EXCLUDED FROM SEMANTICS, not hidden: the field carries this text as its own accessibility label, so leaving
        // the caption in the tree would read it out twice.
        ExcludeSemantics(
          child: BrandText(
            l10n.accountCodeLabel.toUpperCase(),
            TypeScale.label.copyWith(letterSpacing: 1.4),
            BrandGold.brightGold,
          ),
        ),
        const SizedBox(height: Space.s2),
        TextLine(
          semanticLabel: l10n.accountCodeLabel,
          controller: _controller,
          focusNode: _focus,
          keyboardType: TextInputType.number,
          align: TextAlign.center,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_maxCodeLength),
          ],
        ),
        if (widget.invalid) ...[
          const SizedBox(height: Space.s3),
          // A rejected code is a fact, not an accusation: no shake, no error sound, no red.
          BrandText(
            l10n.accountCodeInvalid,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
        ],
        const SizedBox(height: Space.s4),
        Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.lock_outline,
                size: 18,
                color: BrandGold.champagneSolid,
              ),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              child: BrandText(
                l10n.authCodePrivate,
                TypeScale.caption,
                BrandGold.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s6),
        BrandButton(
          label: l10n.accountCodeResend,
          onPressed: widget.busy ? null : widget.onResend,
          kind: BrandButtonKind.outline,
        ),
      ],
    );
  }
}
