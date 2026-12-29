import 'dart:math' as math;

import 'package:flutter/material.dart';

const coolantBlue = Color(0xFF42A5F5);
const coolantGreen = Color(0xFF2ECC71);
const coolantYellow = Color(0xFFF1C40F);
const coolantRed = Color(0xFFE74C3C);

Color coolantGaugeColor(double fahrenheit) {
  if (fahrenheit < 160) return coolantBlue;
  if (fahrenheit < 225) return coolantGreen;
  if (fahrenheit < 240) return coolantYellow;
  return coolantRed;
}

class GaugeBand {
  const GaugeBand(this.end, this.color);
  final double end;
  final Color color;
}

class TabletGauge extends StatelessWidget {
  const TabletGauge({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.valueText,
    required this.min,
    required this.max,
    required this.color,
    required this.bands,
    required this.tickLabel,
  });

  final String label;
  final String unit;
  final double? value;
  final String valueText;
  final double min;
  final double max;
  final Color color;
  final List<GaugeBand> bands;
  final String Function(double) tickLabel;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxWidth;
          return CustomPaint(
            painter: _GaugePainter(
              value: value,
              min: min,
              max: max,
              color: color,
              bands: bands,
              tickLabel: tickLabel,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      valueText,
                      maxLines: 1,
                      style: TextStyle(
                        color: value == null ? Colors.white54 : color,
                        fontSize: size * .22,
                        height: 1,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(unit, style: TextStyle(color: Colors.white70, fontSize: size * .075)),
                  ],
                ),
                // Sits in the open 90° at the bottom, clear of the end tick labels.
                Positioned(
                  top: size * .80,
                  child: Text(label, style: TextStyle(color: Colors.white70, fontSize: size * .07)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.bands,
    required this.tickLabel,
  });

  final double? value;
  final double min;
  final double max;
  final Color color;
  final List<GaugeBand> bands;
  final String Function(double) tickLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .46;
    const start = math.pi * .75;
    const sweep = math.pi * 1.5;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(center, radius * 1.07, Paint()..color = const Color(0xFF30414C));
    canvas.drawCircle(center, radius * 1.025, Paint()..color = const Color(0xFF07100F));

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .10;
    double previous = min;
    for (final band in bands) {
      final end = band.end.clamp(min, max);
      if (end > previous) {
        arc.color = band.color.withValues(alpha: .3);
        canvas.drawArc(rect, start + sweep * (previous - min) / (max - min),
            sweep * (end - previous) / (max - min), false, arc);
        previous = end;
      }
    }
    if (value != null) {
      final fraction = ((value! - min) / (max - min)).clamp(0.0, 1.0);
      arc.color = color;
      canvas.drawArc(rect, start, sweep * fraction, false, arc);
      final angle = start + sweep * fraction;
      final tip = center + Offset(math.cos(angle), math.sin(angle)) * (radius * .82);
      canvas.drawCircle(tip, radius * .035, Paint()..color = color);
    }

    for (var i = 0; i <= 10; i++) {
      final angle = start + sweep * i / 10;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + direction * radius * .78,
          center + direction * radius * .84,
          Paint()..color = Colors.white70..strokeWidth = 1.5);
      if (i.isEven) {
        final painter = TextPainter(
          text: TextSpan(
            text: tickLabel(min + (max - min) * i / 10),
            style: TextStyle(color: Colors.white70, fontSize: radius * .13),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final position = center + direction * radius * .67;
        painter.paint(canvas, position - Offset(painter.width / 2, painter.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) => true;
}
