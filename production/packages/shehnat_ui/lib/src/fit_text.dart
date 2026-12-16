import 'package:material_ui/material_ui.dart';

/// Labels, amounts and times stay on one line, shrinking to fit when space is
/// short. Sentences wrap as usual.
class ShehnatFitText extends StatelessWidget {
  const ShehnatFitText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
  });
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;

  /// Long enough for "Posted · 14 Dec, 6:30 PM".
  static bool isShort(String text) =>
      text.length <= 24 || text.trim().split(RegExp(r'\s+')).length <= 2;

  @override
  Widget build(BuildContext context) {
    final short = isShort(text);
    final child = Text(
      text,
      style: style,
      textAlign: textAlign,
      textDirection: textDirection,
      maxLines: short ? 1 : null,
      softWrap: !short,
    );
    return short
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: switch (textAlign) {
              TextAlign.center => Alignment.center,
              TextAlign.end => AlignmentDirectional.centerEnd,
              _ => AlignmentDirectional.centerStart,
            },
            child: child,
          )
        : child;
  }
}
