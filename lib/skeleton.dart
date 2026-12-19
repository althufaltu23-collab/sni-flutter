import 'package:flutter/material.dart';

/// Grey placeholder blocks shown while real data loads.
class Skeleton extends StatefulWidget {
  final int cards;
  const Skeleton({super.key, this.cards = 4});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bar(double w, double h, {double r = 8}) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Color.lerp(const Color(0xFFE9EDF3), const Color(0xFFF4F6F9), _c.value),
          borderRadius: BorderRadius.circular(r),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      children: [
        _bar(double.infinity, 96, r: 16),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _bar(double.infinity, 74, r: 14)),
            const SizedBox(width: 10),
            Expanded(child: _bar(double.infinity, 74, r: 14)),
            const SizedBox(width: 10),
            Expanded(child: _bar(double.infinity, 74, r: 14)),
          ],
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < widget.cards; i++) ...[
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bar(150, 12),
                const SizedBox(height: 10),
                _bar(double.infinity, 10),
                const SizedBox(height: 7),
                _bar(200, 10),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
