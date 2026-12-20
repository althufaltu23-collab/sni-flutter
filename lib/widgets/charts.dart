import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Run progression across overs for one or two innings.
class WormChart extends StatelessWidget {
  final List<List<int>> series; // cumulative runs per over, per innings
  final List<String> labels;
  final int ballsPerOver;

  const WormChart({
    super.key,
    required this.series,
    required this.labels,
    this.ballsPerOver = 6,
  });

  @override
  Widget build(BuildContext context) {
    final active = <List<int>>[];
    final activeLabels = <String>[];
    for (var i = 0; i < series.length; i++) {
      if (series[i].isNotEmpty) {
        active.add(series[i]);
        activeLabels.add(i < labels.length ? labels[i] : 'Innings ${i + 1}');
      }
    }
    if (active.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(child: Text('No data yet')),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 180,
          child: CustomPaint(
            painter: _WormPainter(active, Theme.of(context).brightness),
            size: Size.infinite,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: <Widget>[
            for (var i = 0; i < active.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.teamPalette[
                          i % AppColors.teamPalette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(activeLabels[i], style: const TextStyle(fontSize: 12)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _WormPainter extends CustomPainter {
  final List<List<int>> series;
  final Brightness brightness;

  _WormPainter(this.series, this.brightness);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = (brightness == Brightness.dark
              ? const Color(0xFF243149)
              : const Color(0xFFE3E8F0))
      ..strokeWidth = 1;

    var maxY = 1;
    var maxX = 1;
    for (final s in series) {
      maxX = math.max(maxX, s.length);
      for (final v in s) {
        maxY = math.max(maxY, v);
      }
    }
    maxY = (maxY / 10).ceil() * 10;

    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    for (var i = 0; i < series.length; i++) {
      final data = series[i];
      if (data.isEmpty) continue;
      final paint = Paint()
        ..color = AppColors.teamPalette[i % AppColors.teamPalette.length]
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final path = Path();
      for (var j = 0; j < data.length; j++) {
        final x = maxX <= 1
            ? size.width
            : size.width * (j + 1) / maxX;
        final y = size.height - (size.height * data[j] / maxY);
        if (j == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);

      final fill = Paint()
        ..color = AppColors.teamPalette[i % AppColors.teamPalette.length]
            .withOpacity(0.10)
        ..style = PaintingStyle.fill;
      final fillPath = Path.from(path)
        ..lineTo(size.width * data.length / maxX, size.height)
        ..lineTo(size.width / maxX, size.height)
        ..close();
      canvas.drawPath(fillPath, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _WormPainter old) => true;
}

/// Runs scored in each over.
class ManhattanChart extends StatelessWidget {
  final List<int> overRuns;
  final int ballsPerOver;

  const ManhattanChart({
    super.key,
    required this.overRuns,
    this.ballsPerOver = 6,
  });

  @override
  Widget build(BuildContext context) {
    if (overRuns.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(child: Text('No data yet')),
      );
    }
    final maxRuns =
        overRuns.reduce((a, b) => a > b ? a : b).clamp(1, 100);
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (var i = 0; i < overRuns.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      '${overRuns[i]}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      height: (110 * overRuns[i] / maxRuns).clamp(3, 110),
                      decoration: BoxDecoration(
                        color: overRuns[i] >= 12
                            ? AppColors.gold
                            : AppColors.pitch,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 8,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF7A879E)
                            : const Color(0xFF8A94A6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shot direction map (wagon wheel).
class WagonWheel extends StatelessWidget {
  final List<int> angles;
  final List<int> runs;

  const WagonWheel({super.key, required this.angles, required this.runs});

  @override
  Widget build(BuildContext context) {
    if (angles.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(
          child: Text(
            'Record shot direction to build the wagon wheel',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SizedBox(
      height: 220,
      child: CustomPaint(
        painter: _WagonPainter(
          angles,
          runs,
          Theme.of(context).brightness,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _WagonPainter extends CustomPainter {
  final List<int> angles;
  final List<int> runs;
  final Brightness brightness;

  _WagonPainter(this.angles, this.runs, this.brightness);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.92);
    final radius = math.min(size.width / 2, size.height * 0.86);

    final ground = Paint()
      ..color = (brightness == Brightness.dark
              ? const Color(0xFF1C2740)
              : const Color(0xFFE8F5EE))
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, ground);

    final ring = Paint()
      ..color = (brightness == Brightness.dark
              ? const Color(0xFF2C3B58)
              : const Color(0xFFC7DDD0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(center, radius * 0.55, ring);

    // pitch
    final pitch = Paint()..color = const Color(0xFFC9A227);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy - radius * 0.10),
        width: radius * 0.10,
        height: radius * 0.22,
      ),
      pitch,
    );

    for (var i = 0; i < angles.length; i++) {
      final a = angles[i] * math.pi / 180.0;
      final r = runs[i];
      final paint = Paint()
        ..color = r >= 6
            ? AppColors.gold
            : r >= 4
                ? AppColors.pitch
                : const Color(0xFF6C7A93)
        ..strokeWidth = r >= 4 ? 2.4 : 1.3
        ..strokeCap = StrokeCap.round;
      final end = Offset(
        center.dx + radius * 0.95 * math.sin(a),
        center.dy - radius * 0.95 * math.cos(a),
      );
      canvas.drawLine(center, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WagonPainter old) => true;
}

/// Simple horizontal bar list used for leaderboards.
class BarRow extends StatelessWidget {
  final String label;
  final String value;
  final double fraction;
  final Color color;

  const BarRow({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    this.color = AppColors.pitch,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: fraction.clamp(0.0, 1.0),
                minHeight: 9,
                backgroundColor: color.withOpacity(0.14),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
