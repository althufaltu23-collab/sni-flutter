import 'package:flutter/material.dart';
import 'theme.dart';
import 'theme_live.dart';

class U {
  static Widget section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 12),
        child: Text(t.toUpperCase(),
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: Color(0xFF7C8798))),
      );

  static Widget card({required Widget child, EdgeInsets? pad}) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: pad ?? const EdgeInsets.all(16),
        decoration: T.card,
        child: child,
      );

  static Widget kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 46,
              child: Text(k,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF98A2B3))),
            ),
            Expanded(
              flex: 54,
              child: Text(v.isEmpty ? 'N/A' : v,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: T.ink)),
            ),
          ],
        ),
      );

  static Widget empty(IconData ic, String title, String msg) => LayoutBuilder(
        builder: (context, box) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight.isFinite ? box.maxHeight : 520),
        child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                  color: Color(0xFFD6DEE9), shape: BoxShape.circle),
              child: Icon(ic, size: 44, color: T.navy),
            ),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF1A2B45))),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(msg,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: T.dim, height: 1.55)),
            ),
          ],
        ),
        ),
        ),
      );

  static PreferredSizeWidget header(BuildContext c, String title) => AppBar(
        backgroundColor: LiveTheme.primary.value,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(title,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
      );
}

String money(dynamic v) {
  final n = (v is num) ? v.toDouble() : 0.0;
  return '₹${n.toStringAsFixed(2)}';
}

String money0(dynamic v) {
  final n = (v is num) ? v.toDouble() : 0.0;
  return '₹${n.toStringAsFixed(0)}';
}

String niceDate(dynamic d) {
  if (d == null) return '—';
  try {
    final x = DateTime.parse('$d');
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${x.day} ${m[x.month - 1]}, ${x.year}';
  } catch (_) {
    return '$d';
  }
}
