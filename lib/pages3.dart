import 'package:flutter/material.dart';
import 'theme.dart';
import 'live_player.dart';
import 'store.dart';
import 'ui.dart';
import 'upload.dart';
import 'services.dart';

/// Classwork, Live Classes, Communication History, CCTV, Doubts, Evaluated Sheets.

class ClassworkScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ClassworkScreen({super.key, required this.student, required this.db});
  @override
  State<ClassworkScreen> createState() => _ClassworkScreenState();
}

class _ClassworkScreenState extends State<ClassworkScreen> {
  late Set<String> _done = Set<String>.from(
      (((widget.student['cwDone'] as List?) ?? [])).map((e) => '$e'));

  Future<void> _toggle(String id) async {
    setState(() {
      if (_done.contains(id)) { _done.remove(id); } else { _done.add(id); }
    });
    final sid = '${widget.student['id']}';
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final x in list) {
        if (x is Map && '${x['id']}' == sid) x['cwDone'] = _done.toList();
      }
      d['students'] = list;
    });
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.student;
    final db = widget.db;
    final v2 = (db['v2'] as Map?) ?? {};
    final cls = '${student['cls'] ?? ''}';
    final list = ((v2['classwork'] as List?) ?? []).where((x) {
      if (x is! Map) return false;
      final c = '${x['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
    return Scaffold(
      appBar: U.header(context, 'Classwork'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.description_rounded, 'No Classwork Yet',
              'Classwork given in class will appear here.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  final cid = '${m['id'] ?? m['title'] ?? ''}';
                  final isDone = _done.contains(cid);
                  return U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${m['title'] ?? 'Classwork'}',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                  color: T.amber,
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text('${m['subject'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFE0912B))),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${m['body'] ?? m['text'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF5A6577),
                                height: 1.5)),
                        const SizedBox(height: 8),
                        Text(niceDate(m['date']),
                            style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF98A2B3))),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _toggle(cid),
                            icon: Icon(
                                isDone
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                size: 18,
                                color: isDone ? T.green : T.dim),
                            label: Text(isDone ? 'Done' : 'Mark as done',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: isDone ? T.green : T.dim)),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class LiveClassesScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const LiveClassesScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final list = (v2['live'] as List?) ?? [];
    return Scaffold(
      appBar: U.header(context, 'Live Classes'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.videocam_rounded, 'No Live Classes',
              'Live class links will appear here when a teacher starts one.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  return U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${m['title'] ?? 'Live Class'}',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                  color: T.greenSoft,
                                  borderRadius: BorderRadius.circular(6)),
                              child: const Text('LIVE',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: T.green)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${m['subject'] ?? ''}',
                            style: const TextStyle(fontSize: 12, color: T.dim)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => LivePlayerScreen(
                                        title: '${m['title'] ?? 'Live Class'}',
                                        url: '${m['link'] ?? m['url'] ?? ''}'))),
                            icon: const Icon(Icons.play_circle_fill_rounded, size: 19),
                            label: const Text('Watch in the app'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: T.green,
                                foregroundColor: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class CommsScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const CommsScreen({super.key, required this.student, required this.db});
  @override
  State<CommsScreen> createState() => _CommsScreenState();
}

class _CommsScreenState extends State<CommsScreen> {
  String _tab = 'sms';
  String _q = '';

  List get _all {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final list = ((v2['comms'] as List?) ?? []).map((x) {
      return (x is Map) ? Map<String, dynamic>.from(x) : <String, dynamic>{};
    }).toList();
    // Only this student's own messages, and only ones a real provider
    // actually accepted. Nothing invented, nothing belonging to anyone else.
    final sid = '${widget.student['id'] ?? ''}'.trim();
    final sname = '${widget.student['name'] ?? ''}'.trim().toLowerCase();
    final sphone = '${widget.student['phone'] ?? ''}'.trim();
    return list.where((m) {
      final id = '${m['msgId'] ?? m['providerId'] ?? m['sid'] ?? ''}';
      if (id.trim().isEmpty) return false;
      final who = '${m['to'] ?? ''}'.trim();
      final whoL = who.toLowerCase();
      return (sid.isNotEmpty && who == sid) ||
          (sphone.isNotEmpty && who == sphone) ||
          (sname.isNotEmpty && whoL == sname);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _all.where((x) {
      final md = '${x['mode'] ?? 'sms'}'.toLowerCase();
      if (_tab != md) return false;
      if (_q.isEmpty) return true;
      return '${x['to'] ?? ''} ${x['body'] ?? ''}'.toLowerCase().contains(_q.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: U.header(context, 'Communication History'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final t in [
                  ['sms', 'SMS'],
                  ['whatsapp', 'WhatsApp'],
                  ['email', 'Email']
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = t[0]),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: _tab == t[0] ? T.navy : Colors.white,
                          border: Border.all(
                              color: _tab == t[0] ? T.navy : const Color(0xFFE3E8F0)),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(t[1],
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _tab == t[0]
                                    ? Colors.white
                                    : const Color(0xFF5A6577))),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
                  hintText: 'Search by recipient, content or status…',
                  hintStyle: TextStyle(color: Color(0xFFA9B2C1), fontSize: 13.5),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              U.empty(Icons.chat_bubble_rounded, 'No Messages',
                  'Your sent messages will appear here.')
            else
              ...list.map((x) {
                final st = '${x['status'] ?? 'ok'}'.toLowerCase();
                final ok = st == 'ok' || st == 'sent' || st == 'delivered';
                final pend = st == 'pending';
                return U.card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${x['to'] ?? '—'}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: ok
                                  ? T.greenSoft
                                  : (pend ? T.amber : T.redSoft),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(ok ? 'Sent' : (pend ? 'Pending' : 'Failed'),
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: ok
                                        ? T.green
                                        : (pend ? const Color(0xFFE0912B) : T.red))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${x['body'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF5A6577),
                              height: 1.5)),
                      const SizedBox(height: 7),
                      Text(niceDate(x['at'] ?? x['date']),
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF98A2B3))),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class CctvScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const CctvScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final list = (v2['cctv'] as List?) ?? [];
    return Scaffold(
      appBar: U.header(context, 'CCTV'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.videocam_off_rounded, 'Live view is not enabled',
              'Your institute has not turned on live camera viewing for parents. Please contact the institute office if you have questions.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  return U.card(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m['title'] ?? 'Camera'}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                              const SizedBox(height: 4),
                              Text('${m['place'] ?? ''}',
                                  style: const TextStyle(fontSize: 11.5, color: T.dim)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                              color: T.greenSoft,
                              borderRadius: BorderRadius.circular(6)),
                          child: const Text('LIVE',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: T.green)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}

class DoubtsScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const DoubtsScreen({super.key, required this.student, required this.db});
  @override
  State<DoubtsScreen> createState() => _DoubtsScreenState();
}

class _DoubtsScreenState extends State<DoubtsScreen> {
  String? _attached;
  bool _sending = false;

  Future<void> _attach() async {
    final url = await Upload.anyFile();
    if (url == null) return;
    setState(() => _attached = url);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('File attached'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// Opens the sheet where the student writes the doubt, attaches a file and
  /// picks the teacher. Only that teacher sees it and only they are notified.
  Future<void> _ask() async {
    final q = TextEditingController();
    final teachers = ((widget.db['teachers'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    String? to = teachers.isEmpty ? null : '${teachers.first['id']}';
    String? file = _attached;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 18,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ask a doubt',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: T.ink)),
              const SizedBox(height: 14),
              TextField(
                controller: q,
                maxLines: 4,
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Write your question or note',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (teachers.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: to,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Send to teacher',
                      border: OutlineInputBorder()),
                  items: teachers
                      .map((t) => DropdownMenuItem(
                          value: '${t['id']}',
                          child: Text('${t['name']} · ${t['subj'] ?? ''}')))
                      .toList(),
                  onChanged: (v) => setSheet(() => to = v),
                ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final u = await Upload.anyFile();
                      if (u != null) setSheet(() => file = u);
                    },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(file == null ? 'Attach file' : 'File attached'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: T.navy,
                        side: const BorderSide(color: Color(0xFFC7D2E0)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _sending
                      ? null
                      : () async {
                          if (q.text.trim().isEmpty) return;
                          setState(() => _sending = true);
                          Navigator.pop(ctx);
                          await _send(q.text.trim(), to, file);
                        },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: T.navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12))),
                  child: Text(_sending ? 'SENDING…' : 'SEND TO TEACHER',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _send(String question, String? teacherId, String? file) async {
    final sid = '${widget.student['id'] ?? ''}';
    final n = DateTime.now();
    final today =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    final rec = <String, dynamic>{
      'id': 'D${n.millisecondsSinceEpoch}',
      'sid': sid,
      'name': '${widget.student['name'] ?? ''}',
      'cls': '${widget.student['cls'] ?? ''}',
      'q': question,
      'to': teacherId ?? '',
      'date': today,
      'a': '',
    };
    if (file != null) rec['file'] = file;
    final ok = await Services.addDoubts(rec);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _attached = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'Sent to your teacher'
          : 'Could not send — check your connection'),
      behavior: SnackBarBehavior.floating,
    ));
    if (ok && teacherId != null && teacherId.isNotEmpty) {
      await Services.sendPush(
        title: 'New doubt from ${widget.student['name'] ?? 'a student'}',
        body: question.length > 90 ? question.substring(0, 90) : question,
        to: teacherId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sid = '${widget.student['id'] ?? ''}';
    final list = ((widget.db['doubts'] as List?) ?? []).where((d) {
      if (d is! Map) return false;
      final s = '${d['sid'] ?? ''}';
      return s.isEmpty || s == sid;
    }).toList().reversed.toList();

    return Scaffold(
      appBar: U.header(context, 'Doubts'),
      backgroundColor: T.canvas,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sending ? null : _ask,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Ask a doubt'),
      ),
      body: list.isEmpty
          ? U.empty(Icons.help_outline_rounded, 'No Doubts',
              "Ask a question and your teacher's answer will appear here.")
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((d) {
                  final m = Map<String, dynamic>.from(d as Map);
                  final ans = '${m['a'] ?? m['answer'] ?? ''}';
                  return U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${m['q'] ?? m['question'] ?? 'Question'}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: ans.isEmpty ? T.amber : T.greenSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(ans.isEmpty ? 'Pending' : 'Answered',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: ans.isEmpty
                                          ? const Color(0xFFE0912B)
                                          : T.green)),
                            ),
                          ],
                        ),
                        if (ans.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F9FC),
                              border: const Border(
                                  left: BorderSide(color: T.indigo, width: 3)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('TEACHER',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: T.indigo)),
                                const SizedBox(height: 4),
                                Text(ans,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF3B4658),
                                        height: 1.5)),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(niceDate(m['date'] ?? m['at']),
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

class SheetsScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const SheetsScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final list = (v2['evaluated'] as List?) ?? [];
    return Scaffold(
      appBar: U.header(context, 'Evaluated Answer Sheets'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.receipt_long_rounded, 'NO EVALUATED SHEETS',
              'Digitally evaluated answer sheets will appear here once published.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: list.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  return U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${m['title'] ?? 'Answer Sheet'}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                  color: T.blue,
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text('${m['subject'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: T.blueIc)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text('Marks: ${m['marks'] ?? '—'}',
                            style: const TextStyle(fontSize: 12, color: T.dim)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}
