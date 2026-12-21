import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'ui.dart';
import 'services.dart';
import 'notify.dart';

/// Real admin actions that actually write to Firebase.
/// Attendance marking, marks entry and notice publishing.

class MarkAttendanceScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const MarkAttendanceScreen(
      {super.key, required this.students, required this.db});
  @override
  State<MarkAttendanceScreen> createState() => _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends State<MarkAttendanceScreen> {
  late String _date;
  final Map<String, bool> _mark = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _date =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    final att = ((widget.db['v4'] as Map?)?['att'] as Map?) ?? {};
    final today = (att[_date] as Map?) ?? {};
    for (final s in widget.students) {
      _mark['${s['id']}'] = today['${s['id']}'] == true;
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v4 = Map<String, dynamic>.from((data['v4'] as Map?) ?? {});
    final att = Map<String, dynamic>.from((v4['att'] as Map?) ?? {});
    final today = <String, dynamic>{};
    _mark.forEach((k, v) => today[k] = v);
    att[_date] = today;
    v4['att'] = att;
    data['v4'] = v4;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Attendance saved for $_date' : 'Could not save'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final present = _mark.values.where((v) => v).length;
    return Scaffold(
      appBar: U.header(context, 'Mark Attendance'),
      backgroundColor: T.canvas,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_date,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: T.ink)),
                      const SizedBox(height: 3),
                      Text('$present of ${_mark.length} present',
                          style: const TextStyle(fontSize: 12, color: T.dim)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    for (final k in _mark.keys) {
                      _mark[k] = true;
                    }
                  }),
                  child: const Text('All present'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: widget.students.length,
              itemBuilder: (_, i) {
                final s = widget.students[i];
                final id = '${s['id']}';
                final on = _mark[id] ?? false;
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: T.card,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s['name'] ?? ''}',
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: T.ink)),
                            Text('$id · ${s['cls'] ?? ''}',
                                style:
                                    const TextStyle(fontSize: 11, color: T.dim)),
                          ],
                        ),
                      ),
                      Switch(
                        value: on,
                        activeColor: T.green,
                        onChanged: (v) => setState(() => _mark[id] = v),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.save_rounded),
        label: Text(_saving ? 'Saving…' : 'Save attendance'),
      ),
    );
  }
}

class EnterMarksScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const EnterMarksScreen(
      {super.key, required this.students, required this.db});
  @override
  State<EnterMarksScreen> createState() => _EnterMarksScreenState();
}

class _EnterMarksScreenState extends State<EnterMarksScreen> {
  final _test = TextEditingController(text: 'Unit Test');
  final _subj = TextEditingController(text: 'Maths');
  final _max = TextEditingController(text: '100');
  final Map<String, TextEditingController> _score = {};
  bool _saving = false;

  @override
  void dispose() {
    _test.dispose();
    _subj.dispose();
    _max.dispose();
    for (final c in _score.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctl(String id) =>
      _score.putIfAbsent(id, () => TextEditingController());

  Future<void> _save() async {
    setState(() => _saving = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final marks = List<dynamic>.from((v2['marks'] as List?) ?? []);
    final max = int.tryParse(_max.text) ?? 100;
    final today =
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
    for (final s in widget.students) {
      final id = '${s['id']}';
      final v = int.tryParse(_ctl(id).text.trim());
      if (v == null) continue;
      // Saving the same test twice used to append a second record, so a
      // student ended up with duplicate rows and the report counted both.
      final test = _test.text.trim();
      final subj = _subj.text.trim();
      final idx = marks.indexWhere((m) =>
          m is Map &&
          '${m['sid']}' == id &&
          '${m['test']}' == test &&
          '${m['subj']}' == subj);
      final row = {
        'sid': id,
        'test': test,
        'subj': subj,
        'score': v,
        'max': max,
        'date': today,
      };
      if (idx >= 0) {
        marks[idx] = row;
      } else {
        marks.add(row);
      }
    }
    v2['marks'] = marks;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (ok) {
      for (final st in widget.students) {
        Notify.student('${st['id']}', 'Marks published',
            '${_subj.text.trim()} — ${_test.text.trim()}');
      }
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Marks saved' : 'Could not save'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Widget _f(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Enter Marks'),
      backgroundColor: T.canvas,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: [
          U.card(
            child: Column(
              children: [
                _f(_test, 'Test name'),
                _f(_subj, 'Subject'),
                _f(_max, 'Maximum marks'),
              ],
            ),
          ),
          ...widget.students.map((s) {
            final id = '${s['id']}';
            return Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: T.card,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${s['name'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: T.ink)),
                        Text(id,
                            style: const TextStyle(fontSize: 10.5, color: T.dim)),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 70,
                    child: TextField(
                      controller: _ctl(id),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        hintText: '—',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.save_rounded),
        label: Text(_saving ? 'Saving…' : 'Save marks'),
      ),
    );
  }
}

class PublishNoticeScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const PublishNoticeScreen({super.key, required this.db});
  @override
  State<PublishNoticeScreen> createState() => _PublishNoticeScreenState();
}

class _PublishNoticeScreenState extends State<PublishNoticeScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _cls = 'all';
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final notices = List<dynamic>.from((data['notices'] as List?) ?? []);
    final n = DateTime.now();
    notices.insert(0, {
      'id': 'N${n.millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'cls': _cls,
      'date':
          '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}',
    });
    data['notices'] = notices;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      // Tell the people the notice was meant for, automatically.
      Notify.cls(_cls == 'all' ? null : _cls, _title.text.trim(),
          _body.text.trim().isEmpty ? 'A new notice was published.' : _body.text.trim());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Notice published'),
          behavior: SnackBarBehavior.floating));
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not publish'),
          behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) {
    final classes = ((widget.db['classes'] as List?) ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Publish Notice'),
      backgroundColor: T.canvas,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: [
          U.card(
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(
                      labelText: 'Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _body,
                  maxLines: 5,
                  decoration: const InputDecoration(
                      labelText: 'Message', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _cls,
                  decoration: const InputDecoration(
                      labelText: 'For class', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('All classes')),
                    ...classes.map((c) =>
                        DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) => setState(() => _cls = v ?? 'all'),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.campaign_rounded),
        label: Text(_saving ? 'Publishing…' : 'Publish notice'),
      ),
    );
  }
}
