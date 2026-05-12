import 'package:flutter/material.dart';

/// Renders text masked by a linear gradient — used for hero headlines like
/// "Master anything with Questionary".
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    required this.style,
    required this.gradient,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final Gradient gradient;
  final TextAlign textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => gradient.createShader(rect),
      child: Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
        style: style.copyWith(color: Colors.white),
      ),
    );
  }
}
