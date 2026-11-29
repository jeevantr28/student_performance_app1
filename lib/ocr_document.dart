class OcrToken {
  const OcrToken({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

class OcrDocument {
  const OcrDocument({required this.text, required this.tokens});

  final String text;
  final List<OcrToken> tokens;
}
