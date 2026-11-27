import 'dart:math';

import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/services/drone_simulator.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:flutter/material.dart';

class RadarWidget extends StatefulWidget {
  final List<Detection> detections;
  final Function(Detection) onOpenDetection;

  const RadarWidget({
    super.key,
    required this.detections,
    required this.onOpenDetection,
  });

  @override
  State<RadarWidget> createState() => _RadarWidgetState();
}

class _RadarWidgetState extends State<RadarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  /// Position d'un drone sur le radar (en pixels depuis le centre).
  Offset _toScreen(Detection d, double radius) {
    final scale = radius / DroneSimulator.maxRange;
    return Offset(d.x * scale, -d.y * scale);
  }

  void _onTap(TapUpDetails details, Size size) {
    final radius = size.width / 2;
    final center = Offset(radius, radius);
    Detection? closest;
    double best = 28; // tolérance du doigt, en pixels
    for (final d in widget.detections) {
      final distance =
          (center + _toScreen(d, radius) - details.localPosition).distance;
      if (distance < best) {
        best = distance;
        closest = d;
      }
    }
    if (closest != null) widget.onOpenDetection(closest);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = widget.detections;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  return GestureDetector(
                    onTapUp: (details) => _onTap(details, size),
                    child: AnimatedBuilder(
                      animation: _sweep,
                      builder: (context, _) => CustomPaint(
                        size: size,
                        painter: _RadarPainter(
                          detections: active,
                          sweepAngle: _sweep.value * 2 * pi,
                          lineColor: theme.colorScheme.primary,
                          labelColor: theme.colorScheme.onSurfaceVariant,
                          background: theme.colorScheme.surfaceContainerHighest,
                          toScreen: _toScreen,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            _legend(warningColor, 'À traiter'),
            _legend(dangerColor, 'Menace'),
            _legend(friendlyColor, 'Ami'),
            _legend(Colors.grey, 'Fausse alerte'),
            _legend(dangerColor, 'Zone protégée (1 km)', ring: true),
          ],
        ),
        const SizedBox(height: 16),
        Text('${active.length} drone(s) dans la zone surveillée',
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Cercles tous les kilomètres. Touchez un drone pour sa fiche.',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        for (final d in active)
          DetectionTile(detection: d, onTap: () => widget.onOpenDetection(d)),
      ],
    );
  }

  Widget _legend(Color color, String label, {bool ring = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ring ? null : color,
            border: ring ? Border.all(color: color, width: 2) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<Detection> detections;
  final double sweepAngle;
  final Color lineColor;
  final Color labelColor;
  final Color background;
  final Offset Function(Detection, double) toScreen;

  _RadarPainter({
    required this.detections,
    required this.sweepAngle,
    required this.lineColor,
    required this.labelColor,
    required this.background,
    required this.toScreen,
  });

  void _label(Canvas canvas, String text, Offset position) {
    final painter = TextPainter(
      text: TextSpan(
          text: text, style: TextStyle(color: labelColor, fontSize: 11)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas,
        position - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final center = Offset(radius, radius);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Fond
    canvas.drawCircle(center, radius, Paint()..color = background);

    // Balayage
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(sweepAngle - pi / 2);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: 2 * pi,
          colors: [
            lineColor.withValues(alpha: 0),
            lineColor.withValues(alpha: 0),
            lineColor.withValues(alpha: 0.35),
          ],
          stops: const [0, 0.8, 1],
        ).createShader(rect),
    );
    canvas.restore();

    // Cercles de distance (1 km)
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = lineColor.withValues(alpha: 0.35);
    const rings = 5;
    for (int i = 1; i <= rings; i++) {
      final r = radius * i / rings;
      canvas.drawCircle(center, r, ringPaint);
      _label(canvas, '$i km', center + Offset(r - 16, -8));
    }

    // Zone protégée
    canvas.drawCircle(
      center,
      radius * DroneSimulator.protectedRadius / DroneSimulator.maxRange,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = dangerColor,
    );

    // Axes
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height),
        ringPaint);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy),
        ringPaint);
    _label(canvas, 'N', Offset(center.dx, 10));
    _label(canvas, 'S', Offset(center.dx, size.height - 10));
    _label(canvas, 'E', Offset(size.width - 10, center.dy));
    _label(canvas, 'O', Offset(10, center.dy));

    // Site protégé
    canvas.drawCircle(center, 5, Paint()..color = lineColor);

    // Drones
    for (final d in detections) {
      final p = center + toScreen(d, radius);
      final color = statusColor(d);
      canvas.drawCircle(p, 12, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(p, 6, Paint()..color = color);

      // Direction du déplacement
      final rad = d.heading * pi / 180;
      canvas.drawLine(
        p,
        p + Offset(sin(rad), -cos(rad)) * 18,
        Paint()
          ..color = color
          ..strokeWidth = 2,
      );
      _label(canvas, '#${d.id}', p + const Offset(0, 18));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => true;
}
