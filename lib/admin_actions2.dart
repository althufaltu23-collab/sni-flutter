import 'package:flutter/material.dart';
import 'theme.dart';
import 'upload.dart';
import 'api.dart';
import 'fee_calc.dart';
import 'ui.dart';
import 'services.dart';
import 'notify.dart';

/// Homework publish, Timetable editor and Fee collection - all writing to Firebase.

class PublishHomeworkScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const PublishHomeworkScreen({super.key, required this.db});
  @override
  State<PublishHomeworkScreen> createState() => _PublishHomeworkScreenState();
}

class _PublishHomeworkScreenState extends State<PublishHomeworkScreen> {
  final _title = TextEditingController();
  final _subj = TextEditingController(text: 'Maths');
  String _cls = 'all';
  bool _saving = false;
  // Homework could not carry a file at all before, even though the student
  // screen already knew how to open one.
  final List<String> _files = [];

  @override
  void dispose() {
    _title.dispose();
    _subj.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final hw = List<dynamic>.from((v2['homework'] as List?) ?? []);
    final n = DateTime.now();
    final today =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    hw.insert(0, {
      'id': 'H${n.millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'subj': _subj.text.trim(),
      'cls': _cls,
      'date': today,
      'due': today,
      if (_files.isNotEmpty) 'file': _files.first,
      if (_files.isNotEmpty) 'files': _files,
    });
    v2['homework'] = hw;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Notify.cls(_cls == 'all' ? null : _cls, 'New homework: ${_subj.text.trim()}',
          _title.text.trim());
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Homework published' : 'Could not publish'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final classes = ((widget.db['classes'] as List?) ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Publish Homework'),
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
                        labelText: 'What is the homework',
                        border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(
                    controller: _subj,
                    decoration: const InputDecoration(
                        labelText: 'Subject', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _cls,
                  decoration: const InputDecoration(
                      labelText: 'For class', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(
                        value: 'all', child: Text('All classes')),
                    ...classes.map((c) =>
                        DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) => setState(() => _cls = v ?? 'all'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            final ups = await Upload.anyFiles();
                            if (!mounted || ups.isEmpty) return;
                            setState(() => _files.addAll(ups));
                          },
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(_files.isEmpty
                        ? 'Attach PDF or any file'
                        : 'Attached (${_files.length}) — add more'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: T.navy,
                      side: BorderSide(color: T.navy.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                if (_files.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      children: _files
                          .map((f) => Chip(
                                label: Text(f.split('/').last,
                                    style: const TextStyle(fontSize: 10.5)),
                                onDeleted: () =>
                                    setState(() => _files.remove(f)),
                              ))
                          .toList(),
                    ),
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
        icon: const Icon(Icons.edit_note_rounded),
        label: Text(_saving ? 'Publishing…' : 'Publish homework'),
      ),
    );
  }
}

class TimetableEditorScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const TimetableEditorScreen({super.key, required this.db});
  @override
  State<TimetableEditorScreen> createState() => _TimetableEditorScreenState();
}

class _TimetableEditorScreenState extends State<TimetableEditorScreen> {
  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  String _cls = '';
  String _day = 'Monday';
  bool _saving = false;
  late Map<String, dynamic> _tt;

  @override
  void initState() {
    super.initState();
    _tt = Map<String, dynamic>.from((widget.db['tt'] as Map?) ?? {});
    final classes = ((widget.db['classes'] as List?) ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    _cls = classes.isEmpty ? 'all' : classes.first;
  }

  List<String> get _periods {
    final c = (_tt[_cls] as Map?) ?? {};
    final d = (c[_day] as List?) ?? [];
    return d.map((e) => e is Map ? '${e['subj'] ?? ''}' : '$e').toList();
  }

  void _add() {
    final ctl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Add period — $_day'),
        content: TextField(
            controller: ctl,
            decoration: const InputDecoration(labelText: 'Subject')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (ctl.text.trim().isEmpty) return;
              setState(() {
                final c = Map<String, dynamic>.from((_tt[_cls] as Map?) ?? {});
                final d = List<dynamic>.from((c[_day] as List?) ?? []);
                d.add({'subj': ctl.text.trim()});
                c[_day] = d;
                _tt[_cls] = c;
              });
              Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _remove(int i) {
    setState(() {
      final c = Map<String, dynamic>.from((_tt[_cls] as Map?) ?? {});
      final d = List<dynamic>.from((c[_day] as List?) ?? []);
      d.removeAt(i);
      c[_day] = d;
      _tt[_cls] = c;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    data['tt'] = _tt;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Timetable saved' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final classes = ((widget.db['classes'] as List?) ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Timetable Editor'),
      backgroundColor: T.canvas,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: [
          U.card(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _cls,
                  decoration: const InputDecoration(
                      labelText: 'Class', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('All classes')),
                    ...classes.map((c) =>
                        DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) => setState(() => _cls = v ?? 'all'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _day,
                  decoration: const InputDecoration(
                      labelText: 'Day', border: OutlineInputBorder()),
                  items: _days
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) => setState(() => _day = v ?? 'Monday'),
                ),
              ],
            ),
          ),
          U.section('Periods on $_day'),
          if (_periods.isEmpty)
            U.card(
                child: const Text('No periods yet. Tap + to add one.',
                    style: TextStyle(fontSize: 12.5, color: T.dim)))
          else
            ...List.generate(_periods.length, (i) {
              return Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: T.card,
                child: Row(
                  children: [
                    Text('${i + 1}.',
                        style: const TextStyle(fontSize: 13, color: T.dim)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(_periods[i],
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: T.ink))),
                    IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: T.red),
                        onPressed: () => _remove(i)),
                  ],
                ),
              );
            }),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'add',
            onPressed: _add,
            backgroundColor: T.indigo,
            foregroundColor: Colors.white,
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: 'save',
            onPressed: _saving ? null : _save,
            backgroundColor: T.navy,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.save_rounded),
            label: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class CollectFeeScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const CollectFeeScreen({super.key, required this.students, required this.db});
  @override
  State<CollectFeeScreen> createState() => _CollectFeeScreenState();
}

class _CollectFeeScreenState extends State<CollectFeeScreen> {
  Map<String, dynamic>? _sel;
  final _amt = TextEditingController();
  String _mode = 'Cash';
  bool _saving = false;

  @override
  void dispose() {
    _amt.dispose();
    super.dispose();
  }

  /// Same calculation as everywhere else. This used to compare a single
  /// month's fee against paidTotal, so a student who owed three months showed
  /// zero here while the student list showed the real amount.
  double _dueOf(Map<String, dynamic> s) => FeeCalc.due(s);

  Future<void> _save() async {
    if (_sel == null) return;
    final amt = double.tryParse(_amt.text.trim());
    if (amt == null || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter a valid amount'),
          behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _saving = true);
    final list = widget.students
        .map((s) => Map<String, dynamic>.from(s))
        .toList();
    final n = DateTime.now();
    final today =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    for (final s in list) {
      if ('${s['id']}' == '${_sel!['id']}') {
        final paid = (s['paidTotal'] is num) ? (s['paidTotal'] as num).toDouble() : 0.0;
        s['paidTotal'] = paid + amt;
        final pays = List<dynamic>.from((s['payments'] as List?) ?? []);
        pays.add({
          'date': today,
          'amt': amt,
          'mode': _mode,
          'rc': 'RCP-${n.millisecondsSinceEpoch.toString().substring(7)}',
          'status': 'paid',
        });
        s['payments'] = pays;
      }
    }
    final ok = await Services.save('students', {'students': list});
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Fee collected' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Collect Fee'),
      backgroundColor: T.canvas,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: [
          U.card(
            child: Column(
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  value: _sel,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Student', border: OutlineInputBorder()),
                  items: widget.students.map((s) {
                    return DropdownMenuItem<Map<String, dynamic>>(
                      value: s,
                      child: Text('${s['name']} · ${s['id']}',
                          overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) {
                    setState(() {
                      _sel = v;
                      final d = _dueOf(v ?? {});
                      _amt.text = d > 0 ? d.toStringAsFixed(0) : '';
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: _amt,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Amount', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _mode,
                  decoration: const InputDecoration(
                      labelText: 'Mode', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                    DropdownMenuItem(value: 'Bank', child: Text('Bank transfer')),
                  ],
                  onChanged: (v) => setState(() => _mode = v ?? 'Cash'),
                ),
              ],
            ),
          ),
          if (_sel != null)
            U.card(
              child: Column(
                children: [
                  U.kv('Student', '${_sel!['name']}'),
                  U.kv('Class', '${_sel!['cls']}'),
                  U.kv('Due now', '₹${_dueOf(_sel!).toStringAsFixed(0)}'),
                ],
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.credit_card_rounded),
        label: Text(_saving ? 'Saving…' : 'Collect fee'),
      ),
    );
  }
}
