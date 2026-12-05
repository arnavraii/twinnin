/// A multi-line editable on a lit plane.
///
/// The sibling of `TextLine`, and separate from it for a reason rather than a
/// preference: `TextLine` is a fixed 48pt single-line control with a hairline
/// baseline, and a report narrative is prose. Making one widget do both would
/// mean a height that is sometimes a token and sometimes content-driven, which
/// is how a primitive turns into the generic form field rule 71 excludes.
///
/// It carries a **required** accessibility label, for the same two reasons
/// `TextLine` does: an unlabelled field is announced as "edit box", and a field
/// the device harness cannot find is a field nobody can drive.
library;

import '../tokens/colours.dart';
import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/shape.dart';
import '../tokens/space.dart';
import '../tokens/typography.dart';

class TextArea extends StatelessWidget {
  const TextArea({
    required this.controller,
    required this.focusNode,
    required this.semanticLabel,
    this.minHeight = 120,
    this.keyboardType = TextInputType.multiline,
    this.maxLines,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String semanticLabel;
  final double minHeight;

  /// A phone number or an email address wants its own keyboard and one line (M9-C). The
  /// defaults are the note field's, so every existing caller is unchanged.
  final TextInputType keyboardType;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Semantics(
      textField: true,
      multiline: maxLines != 1,
      label: semanticLabel,
      child: GestureDetector(
        onTap: focusNode.requestFocus,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.all(Space.s4),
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
            maxLines: maxLines,
            keyboardType: keyboardType,
            selectionColor: surface.action.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }
}
