import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';
import 'opener.dart';

/// Timetable, Notice Board, Gallery, Calendar, Study Center, Syllabus.
/// One file keeps the batch small and the build fast.

class TimetableScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const TimetableScreen({super.key, required this.student, required this.db});
  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  String _open = 'Monday';
  static const _days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];

  Map _for(String d) {
    final tt = (widget.db['tt'] as Map?) ?? {};
    final cls = '${widget.student['cls'] ?? ''}';
    final mine = (tt[cls] as Map?) ?? (tt['all'] as Map?) ?? {};
    final v = mine[d];
    return (v is Map) ? v : {};
  }

  List _periods(String d) {
    final tt = (widget.db['tt'] as Map?) ?? {};
    final cls = '${widget.student['cls'] ?? ''}';
    final mine = (tt[cls] as Map?) ?? (tt['all'] as Map?) ?? {};
    final v = mine[d];
    return (v is List) ? v : [];
  }

  bool get _any => _days.any((d) => _periods(d).isNotEmpty);

  @override
  Widget build(BuildContext context) {
    if (!_any) {
      return Scaffold(
        appBar: U.header(context, 'Class Timetable'),
        backgroundColor: T.canvas,
        body: U.empty(Icons.calendar_month_rounded, 'No Timetable Yet',
            'Your class timetable will appear here once it is published.'),
      );
    }
    return Scaffold(
      appBar: U.header(context, 'Class Timetable'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          children: _days.map((d) {
            final per = _periods(d);
            final open = _open == d;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: T.card,
              child: Column(
                children: [
                  InkWell(
                    onTap: () => setState(() => _open = open ? '' : d),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(d,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ),
                          Icon(open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                              color: const Color(0xFF94A3B8)),
                        ],
                      ),
                    ),
                  ),
                  if (open)
                    if (per.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text('No periods for this day.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF98A2B3))),
                      )
                    else
                      ...per.map((p) {
                        final m = (p is Map) ? p : <String, dynamic>{};
                        final subj = '${m['subj'] ?? m['subject'] ?? p}';
                        final tea = '${m['teacher'] ?? m['tea'] ?? ''}';
                        final tm = '${m['time'] ?? m['t'] ?? ''}';
                        return Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          decoration: const BoxDecoration(
                            border: Border(top: BorderSide(color: Color(0xFFF4F6F9))),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                    color: const Color(0xFFEEF3FA),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.schedule,
                                    size: 16, color: Color(0xFF3B82F6)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(subj,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: T.ink)),
                                    if (tea.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(tea,
                                            style: const TextStyle(
                                                fontSize: 11, color: T.dim)),
                                      ),
                                  ],
                                ),
                              ),
                              if (tm.isNotEmpty)
                                Text(tm,
                                    style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF94A3B8))),
                            ],
                          ),
                        );
                      }),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class NoticeScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const NoticeScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final cls = '${student['cls'] ?? ''}';
    final list = ((db['notices'] as List?) ?? []).where((n) {
      if (n is! Map) return false;
      final c = '${n['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();

    return Scaffold(
      appBar: U.header(context, 'Notice Board'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.campaign_rounded, 'Empty Notice Board',
              'Important announcements and circulars will be posted here.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((n) {
                  final m = Map<String, dynamic>.from(n as Map);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: const Border(
                          left: BorderSide(color: T.indigo, width: 4)),
                      boxShadow: [
                        BoxShadow(
                            color: const Color(0xFF101828).withOpacity(0.05),
                            blurRadius: 10)
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${m['title'] ?? 'Notice'}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: T.ink,
                                height: 1.35)),
                        const SizedBox(height: 7),
                        Text('${m['body'] ?? m['text'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF5A6577),
                                height: 1.55)),
                        const SizedBox(height: 9),
                        Text(niceDate(m['date']),
                            style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF98A2B3))),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class GalleryScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const GalleryScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final cls = '${student['cls'] ?? ''}';
    // Only what the institute uploaded. Student profile photos must never
    // appear here, and an album meant for one class stays in that class.
    final list = ((db['gallery'] as List?) ?? []).where((g) {
      if (g is! Map) return false;
      if (g['fromStudent'] == true) return false;
      final c = '${g['cls'] ?? 'all'}';
      return c.isEmpty || c == 'all' || c == cls;
    }).toList();
    return Scaffold(
      appBar: U.header(context, 'Image Gallery'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.photo_library_rounded, 'No Albums',
              'No institute gallery albums published yet.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 11,
                mainAxisSpacing: 11,
                children: list.map((g) {
                  final m = (g is Map) ? g : <String, dynamic>{};
                  final src = '${m['img'] ?? m['url'] ?? m['src'] ?? m['thumb'] ?? ''}';
                  return GestureDetector(
                    onTap: () => Opener.open(src),
                    child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: const Color(0xFFEEF1F6)),
                        if (src.isNotEmpty)
                          Image.network(src, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox()),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(10, 22, 10, 9),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xC70A1423)],
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m['title'] ?? m['name'] ?? 'Album'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white)),
                                Text(niceDate(m['date']),
                                    style: TextStyle(
                                        fontSize: 9.5,
                                        color: Colors.white.withOpacity(0.8))),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const CalendarScreen({super.key, required this.student, required this.db});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  int _y = DateTime.now().year;
  int _m = DateTime.now().month;
  late String _sel = _key(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  static String _key(int y, int m, int d) =>
      '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

  Map<String, List<String>> get _events {
    final ev = <String, List<String>>{};
    void add(dynamic date, String title) {
      if (date == null) return;
      final k = '$date'.length >= 10 ? '$date'.substring(0, 10) : '$date';
      ev.putIfAbsent(k, () => []).add(title);
    }
    for (final h in ((widget.db['holidays'] as List?) ?? [])) {
      if (h is Map) add(h['date'], '${h['title'] ?? h['name'] ?? 'Holiday'}');
    }
    for (final n in ((widget.db['notices'] as List?) ?? [])) {
      if (n is Map) add(n['date'], '${n['title'] ?? 'Notice'}');
    }
    return ev;
  }

  @override
  Widget build(BuildContext context) {
    const mn = ['January','February','March','April','May','June','July','August','September','October','November','December'];
    const dn = ['SUN','MON','TUE','WED','THU','FRI','SAT'];
    final ev = _events;
    final days = DateTime(_y, _m + 1, 0).day;
    final startDow = DateTime(_y, _m, 1).weekday % 7;
    final todayK = _key(DateTime.now().year, DateTime.now().month, DateTime.now().day);

    return Scaffold(
      appBar: U.header(context, 'Calendar'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                          icon: const Icon(Icons.chevron_left)),
                      Text('${mn[_m - 1]} $_y',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                      IconButton(
                          onPressed: () => setState(() {
                                if (_m == 12) { _m = 1; _y++; } else { _m++; }
                              }),
                          icon: const Icon(Icons.chevron_right)),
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
                        final k = _key(_y, _m, d);
                        final isToday = k == todayK;
                        final hasEv = ev.containsKey(k);
                        final isSel = k == _sel;
                        Color bg = const Color(0xFFF4F6F9);
                        Color fg = const Color(0xFF3B4658);
                        if (isToday) { bg = T.indigo; fg = Colors.white; }
                        else if (hasEv) { bg = T.blue; fg = T.blueIc; }
                        return InkWell(
                          onTap: () => setState(() => _sel = k),
                          child: Container(
                            decoration: BoxDecoration(
                              color: bg,
                              shape: BoxShape.circle,
                              border: isSel && !isToday
                                  ? Border.all(color: T.indigo, width: 1.5)
                                  : null,
                            ),
                            child: Center(
                              child: Text('$d',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: fg)),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
            U.section('Events on ${niceDate(_sel)}'),
            if ((ev[_sel] ?? []).isEmpty)
              U.card(
                child: const Text('No events for selected date.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF98A2B3))),
              )
            else
              U.card(
                child: Column(
                  children: (ev[_sel] ?? [])
                      .map((t) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_month_rounded,
                                    size: 17, color: T.blueIc),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(t,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: T.ink)),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StudyScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const StudyScreen({super.key, required this.student, required this.db});
  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  String _q = '';
  String _sub = 'All';

  List get _notes {
    final cls = '${widget.student['cls'] ?? ''}';
    return ((widget.db['notes'] as List?) ?? []).where((n) {
      if (n is! Map) return false;
      final c = '${n['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
  }

  List get _syl {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final cls = '${widget.student['cls'] ?? ''}';
    return ((v2['syllabus'] as List?) ?? []).where((n) {
      if (n is! Map) return false;
      final c = '${n['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
  }

  List<String> get _subjects {
    final s = <String>{};
    for (final n in [..._notes, ..._syl]) {
      if (n is Map && '${n['subject'] ?? ''}'.isNotEmpty) s.add('${n['subject']}');
    }
    return ['All', ...s];
  }

  bool _keep(dynamic n) {
    if (n is! Map) return false;
    if (_sub != 'All' && '${n['subject'] ?? ''}' != _sub) return false;
    if (_q.isEmpty) return true;
    return '${n['title'] ?? ''} ${n['subject'] ?? ''}'
        .toLowerCase()
        .contains(_q.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final syl = _syl.where(_keep).toList();
    final notes = _notes.where(_keep).toList();
    return Scaffold(
      appBar: U.header(context, 'Study Center'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE3E8F0)),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                  icon: Icon(Icons.search, size: 18, color: Color(0xFFA9B2C1)),
                  hintText: 'Search for topic or material…',
                  hintStyle: TextStyle(color: Color(0xFFA9B2C1), fontSize: 13.5),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _subjects.map((s) {
                  final on = _sub == s;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _sub = s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 15, vertical: 8),
                        decoration: BoxDecoration(
                          color: on ? T.navy : Colors.white,
                          border: Border.all(
                              color: on ? T.navy : const Color(0xFFE3E8F0)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(s,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: on ? Colors.white : const Color(0xFF5A6577))),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            U.section('Syllabus Topics'),
            if (syl.isEmpty)
              U.card(
                child: const Text('No syllabus topics yet.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF98A2B3))),
              )
            else
              ...syl.map((x) {
                final m = Map<String, dynamic>.from(x as Map);
                return U.card(
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: T.violet,
                            borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.menu_book_rounded,
                            size: 17, color: T.violetIc),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${m['title'] ?? 'Topic'}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: T.ink)),
                            Text(
                                '${m['subject'] ?? ''}${m['chapter'] != null ? ' · ${m['chapter']}' : ''}',
                                style: const TextStyle(fontSize: 11, color: T.dim)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
                    ],
                  ),
                );
              }),
            U.section('Study Materials'),
            if (notes.isEmpty)
              U.card(
                child: const Text('No study material yet.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF98A2B3))),
              )
            else
              ...notes.map((x) {
                final m = Map<String, dynamic>.from(x as Map);
                return InkWell(
                  onTap: () => Opener.open('${m['file'] ?? ''}'),
                  child: U.card(
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: T.violet,
                            borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.description_rounded,
                            size: 17, color: T.violetIc),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${m['title'] ?? 'Material'}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: T.ink)),
                            Text('${m['subject'] ?? ''} · ${niceDate(m['date'])}',
                                style: const TextStyle(fontSize: 11, color: T.dim)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
                    ],
                  ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class SyllabusScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const SyllabusScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final cls = '${student['cls'] ?? ''}';
    final list = ((v2['syllabus'] as List?) ?? []).where((n) {
      if (n is! Map) return false;
      final c = '${n['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
    return Scaffold(
      appBar: U.header(context, 'Syllabus'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.menu_book_rounded, 'No Syllabus Yet',
              'Your syllabus will appear here once it is published.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  return U.card(
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              color: T.violet,
                              borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.menu_book_rounded,
                              size: 17, color: T.violetIc),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m['title'] ?? 'Topic'}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: T.ink)),
                              Text('${m['subject'] ?? ''}',
                                  style: const TextStyle(fontSize: 11, color: T.dim)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}
