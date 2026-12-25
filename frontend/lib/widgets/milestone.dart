import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A painted kilometre stone. The cap colour is the severity and the number is
/// the priority score, so a list of reports can be scanned like a roadside.
class Milestone extends StatelessWidget {
  const Milestone({
    super.key,
    required this.text,
    required this.cap,
    this.caption,
    this.width = 48,
    this.semanticLabel,
  });

  factory Milestone.report(int score, Severity severity, {double width = 48, bool resolved = false}) => Milestone(
        text: '$score',
        cap: resolved ? AppColors.board : severity.color,
        caption: width >= 80 ? 'priority' : null,
        width: width,
        semanticLabel: 'Priority $score of 100, severity ${severity.label}',
      );

  final String text;
  final Color cap;
  final String? caption;
  final double width;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displaySmall!;
    return Semantics(
      label: semanticLabel ?? text,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: width * 1.22,
        child: CustomPaint(
          painter: _StonePainter(cap),
          child: Padding(
            padding: EdgeInsets.fromLTRB(width * 0.1, width * 0.47, width * 0.1, width * 0.08),
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(text, style: style.copyWith(height: 1)),
                  if (caption != null) Text(caption!, style: style.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StonePainter extends CustomPainter {
  _StonePainter(this.cap);
  final Color cap;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stone = Path()
      ..moveTo(0, h)
      ..lineTo(0, w * 0.5)
      ..arcToPoint(Offset(w, w * 0.5), radius: Radius.circular(w * 0.5))
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(stone, Paint()..color = AppColors.stone);
    canvas.save();
    canvas.clipPath(stone);
    canvas.drawRect(Rect.fromLTRB(0, -w, w, w * 0.42), Paint()..color = cap);
    canvas.restore();
    canvas.drawPath(
      stone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w < 80 ? 1.5 : 2.5
        ..color = AppColors.tar,
    );
  }

  @override
  bool shouldRepaint(_StonePainter old) => old.cap != cap;
}
