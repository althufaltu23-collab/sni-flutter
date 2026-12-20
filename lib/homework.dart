import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';
import 'services.dart';
import 'opener.dart';
import 'upload.dart';
import 'store.dart';

class HomeworkScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const HomeworkScreen({super.key, required this.student, required this.db});
  @override
  State<HomeworkScreen> createState() => _HomeworkScreenState();
}

class _HomeworkScreenState extends State<HomeworkScreen> {
  String _tab = 'all';

  /// The student's own submissions live on their own record, so the office can
  /// read them and nobody else's.
  List get _subs => (widget.student['hwSubs'] as List?) ?? [];

  Map<String, dynamic>? _subFor(String id) {
    for (final x in _subs) {
      if (x is Map && '${x['hw']}' == id) return Map<String, dynamic>.from(x);
    }
    return null;
  }

  String _statusOf(String id) {
    final sub = _subFor(id);
    if (sub == null) return 'pending';
    return '${sub['status'] ?? 'submitted'}';
  }

  Future<void> _openSubmit(Map<String, dynamic> m) async {
    final id = '${m['id'] ?? m['title']}';
    final existing = _subFor(id);
    String? file = existing?['file'] as String?;
    bool done = existing?['done'] == true;
    final note = TextEditingController(text: '${existing?['note'] ?? ''}');

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              18, 18, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${m['title'] ?? 'Homework'}',
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 14),
            CheckboxListTile(
              value: done,
              onChanged: (v) => setSheet(() => done = v ?? false),
              title: const Text('I have completed this homework',
                  style: TextStyle(fontSize: 13)),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 6),
            TextField(
              controller: note,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Note for the teacher (optional)',
                  border: OutlineInputBorder()),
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
                  label: Text(file == null ? 'Attach file' : 'Attached',
                      style: const TextStyle(fontSize: 12.5)),
                ),
              ),
              if (file != null)
                IconButton(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  onPressed: () => Opener.open(file!),
                ),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  if (!done && file == null) return;
                  final sid = '${widget.student['id']}';
                  final list = List<dynamic>.from(_subs)
                    ..removeWhere((x) => x is Map && '${x['hw']}' == id);
                  list.add({
                    'hw': id,
                    'title': '${m['title'] ?? ''}',
                    'done': done,
                    'note': Services.clean(note.text),
                    if (file != null) 'file': file,
                    'at': DateTime.now().toIso8601String(),
                    'status': 'submitted',
                  });
                  final ok = await Store.update('students', (d) {
                    for (final st in (d['students'] as List? ?? [])) {
                      if (st is Map && '${st['id']}' == sid) {
                        st['hwSubs'] = list;
                      }
                    }
                  });
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (ok) {
                    await Services.sendPush(
                      title: 'Homework submitted',
                      body:
                          '${widget.student['name']} submitted "${m['title'] ?? ''}".',
                      to: _ownerOf(widget.student),
                    );
                  }
                  if (!mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok
                          ? 'Sent to your teacher'
                          : 'Could not send, try again'),
                      behavior: SnackBarBehavior.floating));
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13)),
                child: const Text('Submit to teacher'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  List get _hw {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final all = (v2['homework'] as List?) ?? [];
    final cls = '${widget.student['cls'] ?? ''}';
    return all.where((x) {
      if (x is! Map) return false;
      final c = '${x['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
  }

  /// The teacher who owns this student. Falls back to the main admin so a
  /// record with no owner still reaches somebody.
  static String _ownerOf(Map<String, dynamic> st) {
    final o = '${st['owner'] ?? ''}'.trim();
    return o.isEmpty ? 'ADM-1' : o;
  }

  @override
  Widget build(BuildContext context) {
    final list = _hw;
    const tabs = [
      ['all', 'All'],
      ['pending', 'Pending'],
      ['submitted', 'Submitted'],
      ['evaluated', 'Evaluated'],
    ];

    return Scaffold(
      appBar: U.header(context, 'Homework'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: tabs.map((t) {
                  final on = _tab == t[0];
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = t[0]),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: on ? T.navy : Colors.white,
                          border: Border.all(
                              color: on ? T.navy : const Color(0xFFE3E8F0)),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(t[1],
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: on ? Colors.white : const Color(0xFF5A6577))),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              U.empty(Icons.edit_note_rounded, 'No Homework Yet',
                  'When your teachers assign homework, it will appear here.')
            else
              ...list.map((x) {
                final m = Map<String, dynamic>.from(x as Map);
                return U.card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                  color: T.indigo, shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Text('${m['subj'] ?? 'General'}'.toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: T.indigo,
                                  letterSpacing: 0.6)),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text('${m['title'] ?? 'Homework'}',
                          style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: T.ink,
                              height: 1.35)),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          const Icon(Icons.schedule,
                              size: 13, color: Color(0xFFA9B2C1)),
                          const SizedBox(width: 5),
                          Text(niceDate(m['due'] ?? m['date']),
                              style: const TextStyle(fontSize: 11.5, color: T.dim)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                              color: _statusOf('${m['id'] ?? m['title']}') == 'pending'
                                  ? T.amber
                                  : T.green,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(
                              _statusOf('${m['id'] ?? m['title']}') == 'pending'
                                  ? 'Pending'
                                  : 'Submitted',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: _statusOf('${m['id'] ?? m['title']}') == 'pending'
                                      ? const Color(0xFFE0912B)
                                      : const Color(0xFF1F9D55))),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _openSubmit(m),
                          icon: const Icon(Icons.upload_rounded, size: 15),
                          label: const Text('Submit', style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                              foregroundColor: T.navy,
                              padding: const EdgeInsets.symmetric(horizontal: 8)),
                        ),
                      ]),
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
