/// The message composer (M8-B).
///
/// **It clears only on a handed-off send.** The text goes to the controller's
/// outbox before the request leaves, so clearing the field is not optimism — the
/// message is somewhere that survives a failure, and the person can retry it
/// from the thread. If the hand-off itself is refused (an empty message), the
/// text stays exactly where it was.
///
/// **It is enabled by the SERVER's answer**, passed in as [enabled], which the
/// screen reads from `can_send` on every poll. A composer that stayed enabled
/// because the client thought a connection existed would invite someone to type
/// a message that cannot be delivered.
///
/// It carries a **required** accessibility label, for the reason every field in
/// this design system does: an unlabelled field is announced as "edit box", and
/// a field the device harness cannot find is a field nobody can drive.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../design/components/pill.dart';
import '../../design/surface.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';

class Composer extends StatefulWidget {
  const Composer({
    required this.enabled,
    required this.label,
    required this.sendLabel,
    required this.onSend,
    super.key,
  });

  /// The server's `can_send`. Never a local inference (rule 6).
  final bool enabled;
  final String label;
  final String sendLabel;
  final void Function(String body) onSend;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _text.addListener(_onChanged);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  void _send() {
    final body = _text.text.trim();
    // Nothing is handed off and nothing is cleared. An empty send is a no-op,
    // not an error treatment — someone tapping Send on an empty field has made
    // no mistake worth flagging.
    if (body.isEmpty || !widget.enabled) return;
    widget.onSend(body);
    // Safe to clear: the text now lives in the outbox, which keeps it through a
    // timeout, an offline send and an auth refresh.
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final ready = widget.enabled && _text.text.trim().isNotEmpty;

    return Padding(
      // NO KEYBOARD INSET HERE. `TwinninScreen` already insets the whole body
      // by `viewInsets.bottom` — adding it again applied the keyboard height
      // TWICE, which on a device pushed the composer up under the header and
      // squeezed the thread to nothing. Found on the device with the keyboard
      // open; invisible in a widget test, where no IME ever appears.
      padding: const EdgeInsets.only(
        left: Layout.gutter,
        right: Layout.gutter,
        top: Space.s2,
        bottom: Space.s3,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              textField: true,
              multiline: true,
              label: widget.label,
              enabled: widget.enabled,
              child: GestureDetector(
                onTap: widget.enabled ? _focus.requestFocus : null,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: Layout.touchTarget,
                    // A composer that can grow for ever pushes the thread off
                    // screen. Four lines, then it scrolls inside itself.
                    maxHeight: 132,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s4,
                    vertical: Space.s3,
                  ),
                  decoration: BoxDecoration(
                    color: surface.raised,
                    borderRadius: Shapes.mediaInset,
                    // A hairline where a real edge exists: the field is a
                    // different plane from the surface behind it (AP-2).
                    border: Border(bottom: BorderSide(color: surface.hairline)),
                  ),
                  // No scroll view around the editable: EditableText scrolls
                  // itself inside the bounded box above, and a second
                  // Scrollable around it would be two scroll positions for one
                  // field.
                  child: EditableText(
                    controller: _text,
                    focusNode: _focus,
                    readOnly: !widget.enabled,
                    style: TypeScale.bodyL.copyWith(
                      // `ink.lo` is the floor and is never used for body
                      // text on this plane (rule 26).
                      color: widget.enabled ? surface.inkHi : surface.inkMid,
                    ),
                    cursorColor: surface.action,
                    backgroundCursorColor: surface.hairline,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    // NEWLINE, not send. A multi-line message is normal, and
                    // hijacking the return key to send loses paragraphs.
                    textInputAction: TextInputAction.newline,
                    selectionColor: surface.action.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s3),
          // A real control, not an icon tap, and a design-system pill rather
          // than a hand-rolled box: quiet emphasis, because the one
          // accent-filled element a screen may carry is not spent here
          // (rule 22). Disabled by passing a null handler, which dims it
          // without greying it into illegibility.
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s1),
            child: Pill(
              label: widget.sendLabel,
              emphasis: PillEmphasis.quiet,
              onPressed: ready ? _send : null,
            ),
          ),
        ],
      ),
    );
  }
}
