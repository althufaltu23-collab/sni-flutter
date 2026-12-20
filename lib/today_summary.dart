import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';

/// What happened today, in one place.
///
/// The office gets an institute-wide view: how many were marked present, what
/// homework went out, what notices were posted. A student gets the same idea
/// narrowed to their own class, so a parent opening the app sees the day at a
/// glance instead of hunting through five screens.
class TodaySummaryScreen extends StatelessWidget {
  final Map<String, dynamic> db;
  final Map<String, dynamic>? student;
  const TodaySummaryScreen({super.key, required this.db, this.student});

  String get _today {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final v4 = (db['v4'] as Map?) ?? {};
    final cls = student == null ? '' : '${student!['cls'] ?? ''}';

    // attendance recorded today
    final att = ((v4['att'] as Map?) ?? {})[_today] as Map? ?? {};
    var present = 0;
    for (final v in att.values) {
      if (v == true) present++;
    }

    // homework that went out, narrowed to the student's class
    final hw = ((v2['homework'] as List?) ?? []).where((x) {
      if (x is! Map) return false;
      final d = '${x['date'] ?? ''}';
      if (!d.startsWith(_today)) return false;
      if (cls.isEmpty) return true;
      final c = '${x['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();

    final notices = ((db['notices'] as List?) ?? []).where((x) {
      if (x is! Map) return false;
      return '${x['date'] ?? ''}'.startsWith(_today);
    }).toList();

    final cw = ((v2['classwork'] as List?) ?? []).where((x) {
      if (x is! Map) return false;
      if (!'${x['date'] ?? ''}'.startsWith(_today)) return false;
      if (cls.isEmpty) return true;
      final c = '${x['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();

    final who = student == null
        ? 'Institute-wide'
        : '${student!['name'] ?? ''} · $cls';

    return Scaffold(
      appBar: U.header(context, 'Today Summary'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 40), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: T.navy, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_today,
                style: const TextStyle(
                    fontSize: 12, color: Colors.white70, letterSpacing: 0.6)),
            const SizedBox(height: 6),
            Text(who,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 16),
        _tile(Icons.event_available_rounded, 'Attendance',
            att.isEmpty ? 'Not marked yet' : '$present present'),
        _tile(Icons.edit_note_rounded, 'Homework',
            hw.isEmpty ? 'Nothing given today' : '${hw.length} given'),
        _tile(Icons.menu_book_rounded, 'Classwork',
            cw.isEmpty ? 'Nothing recorded' : '${cw.length} entries'),
        _tile(Icons.campaign_rounded, 'Notices',
            notices.isEmpty ? 'No new notice' : '${notices.length} posted'),
        if (hw.isNotEmpty) ...[
          const SizedBox(height: 18),
          U.section('Homework today'),
          ...hw.map((m) => _row('${m['subj'] ?? ''}', '${m['title'] ?? ''}')),
        ],
        if (notices.isNotEmpty) ...[
          const SizedBox(height: 18),
          U.section('Notices today'),
          ...notices.map((m) => _row('', '${m['title'] ?? ''}')),
        ],
        if (cw.isNotEmpty) ...[
          const SizedBox(height: 18),
          U.section('Classwork today'),
          ...cw.map((m) => _row('${m['subj'] ?? ''}', '${m['title'] ?? ''}')),
        ],
      ]),
    );
  }

  Widget _tile(IconData ic, String title, String value) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: T.card,
        child: Row(children: [
          Icon(ic, size: 20, color: T.navy),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: T.ink)),
          ),
          Text(value,
              style: const TextStyle(fontSize: 12.5, color: T.dim)),
        ]),
      );

  Widget _row(String subj, String title) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: T.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (subj.isNotEmpty)
            Text(subj.toUpperCase(),
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: T.indigo,
                    letterSpacing: 0.5)),
          if (subj.isNotEmpty) const SizedBox(height: 4),
          Text(title,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: T.ink,
                  height: 1.35)),
        ]),
      );
}
