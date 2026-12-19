import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';

class AttendanceScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const AttendanceScreen({super.key, required this.student, required this.db});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  int _y = DateTime.now().year;
  int _m = DateTime.now().month;

  Map get _att {
    final v4 = (widget.db['v4'] as Map?) ?? {};
    return (v4['att'] as Map?) ?? {};
  }

  String get _sid => '${widget.student['id'] ?? ''}';

  @override
  Widget build(BuildContext context) {
    final att = _att;
    int tot = 0, pre = 0, abs = 0, late = 0, half = 0;
    att.forEach((k, rec) {
      if (rec is! Map) return;
      if (!rec.containsKey(_sid)) return;
      final v = rec[_sid];
      tot++;
      if (v == true) {
        pre++;
      } else if (v == 'late') {
        late++;
      } else if (v == 'half') {
        half++;
      } else {
        abs++;
      }
    });
    final pct = tot > 0 ? ((pre / tot) * 100).round() : 0;
    final first = DateTime(_y, _m, 1);
    final days = DateTime(_y, _m + 1, 0).day;
    final startDow = first.weekday % 7;
    const mn = ['January','February','March','April','May','June','July','August','September','October','November','December'];
    const dn = ['SUN','MON','TUE','WED','THU','FRI','SAT'];

    return Scaffold(
      appBar: U.header(context, 'Attendance History'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [T.navy, T.navy2]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall Attendance',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withOpacity(0.9))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text('$pct%',
                            style: const TextStyle(
                                fontSize: 31,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('$pre / $tot Days',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: pct / 100,
                      minHeight: 8,
                      backgroundColor: Colors.white.withOpacity(0.22),
                      valueColor: const AlwaysStoppedAnimation(Color(0xFF5BE49B)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.55,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              children: [
                _chip('$pre', 'Present', T.green),
                _chip('$abs', 'Absent', T.red),
                _chip('$half', 'Half Day', const Color(0xFF8B5CF6)),
                _chip('$late', 'Late', const Color(0xFFE0912B)),
                _chip('$tot', 'Total Days', T.slateIc),
                _chip('$pct%', 'Rate', T.navy),
              ],
            ),
            const SizedBox(height: 14),
            U.card(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => setState(() {
                          if (_m == 1) { _m = 12; _y--; } else { _m--; }
                        }),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('${mn[_m - 1]} $_y',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                      IconButton(
                        onPressed: () => setState(() {
                          if (_m == 12) { _m = 1; _y++; } else { _m++; }
                        }),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    children: [
                      ...dn.map((d) => Center(
                            child: Text(d,
                                style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: (d == 'SUN' || d == 'SAT')
                                        ? T.red
                                        : const Color(0xFF98A2B3))),
                          )),
                      ...List.generate(startDow, (_) => const SizedBox()),
                      ...List.generate(days, (i) {
                        final d = i + 1;
                        final key = '$_y-${_m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
                        final rec = att[key];
                        final v = (rec is Map) ? rec[_sid] : null;
                        Color bg = const Color(0xFFF4F6F9);
                        Color fg = const Color(0xFF3B4658);
                        Color? ring;
                        if (v == true) { bg = T.greenSoft; fg = T.green; ring = T.green; }
                        else if (v == 'late') { bg = T.amber; fg = const Color(0xFFE0912B); ring = const Color(0xFFE0912B); }
                        else if (v == 'half') { bg = T.violet; fg = const Color(0xFF8B5CF6); ring = const Color(0xFF8B5CF6); }
                        else if (v == false) { bg = T.redSoft; fg = T.red; ring = T.red; }
                        return Container(
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                            border: ring != null ? Border.all(color: ring, width: 1.5) : null,
                          ),
                          child: Center(
                            child: Text('$d',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: fg)),
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: T.line),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    children: [
                      _leg(T.green, 'Present'),
                      _leg(T.red, 'Absent'),
                      _leg(const Color(0xFF8B5CF6), 'Half Day'),
                      _leg(const Color(0xFFE0912B), 'Late'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String n, String l, Color c) => Container(
        decoration: T.card,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(n,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: c)),
            const SizedBox(height: 3),
            Text(l,
                style: const TextStyle(
                    fontSize: 10.5, color: T.dim, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _leg(Color c, String t) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(t, style: const TextStyle(fontSize: 11, color: T.dim)),
        ],
      );
}
