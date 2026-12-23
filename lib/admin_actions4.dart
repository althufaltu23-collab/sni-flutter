import 'package:flutter/material.dart';
import 'theme.dart';
import 'store.dart';
import 'api.dart';
import 'ui.dart';
import 'services.dart';

/// Seven more admin actions: Staff, Classes, Fee Heads, Late Fine, Promote,
/// ID Cards and Notifications. All read and write real Firebase data.

// 1 ------------------------------------------------------------------ Staff
class StaffScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const StaffScreen({super.key, required this.db});
  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  late List<Map<String, dynamic>> _t = ((widget.db['teachers'] as List?) ?? [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
  bool _busy = false;

  /// Saves the staff list and then re-reads it from the server.
  ///
  /// This used to write `_t` straight back. `_t` was copied once when the
  /// screen opened, so it went stale: a teacher who had just been deleted came
  /// back, and other teachers were wiped. Now the document is re-read first
  /// and only the teachers key is replaced, then the screen is reloaded from
  /// what the server actually holds.
  Future<void> _save() async {
    setState(() => _busy = true);
    final mine = _t.map((e) => Map<String, dynamic>.from(e)).toList();
    final ok = await Store.update('institute', (d) {
      d['teachers'] = mine;
    });
    // Always re-read, so the list on screen is the list on the server.
    try {
      final fresh = await Api.loadAll();
      if (mounted) {
        setState(() {
          _t = ((fresh['teachers'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Staff saved' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
  }

  void _add() {
    final name = TextEditingController();
    final subj = TextEditingController();
    final pin = TextEditingController(text: '1234');
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('New staff'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
        TextField(controller: subj, decoration: const InputDecoration(labelText: 'Subject')),
        TextField(controller: pin, decoration: const InputDecoration(labelText: 'PIN')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () {
          if (name.text.trim().isEmpty) return;
          setState(() => _t.add({
                'id': 'T-${_t.length + 1}',
                'name': name.text.trim(),
                'subj': subj.text.trim(),
                'pin': pin.text.trim().isEmpty ? '1234' : pin.text.trim(),
                'admin': true,
              }));
          Navigator.pop(context);
          _save();
        }, child: const Text('Add')),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Staff'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add, backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add staff')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
          children: List.generate(_t.length, (i) {
            final s = _t[i];
            return Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(14),
              decoration: T.card,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s['name'] ?? ''}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                  Text('${s['id']} · ${s['subj'] ?? ''} · PIN ${s['pin'] ?? ''}', style: const TextStyle(fontSize: 11, color: T.dim)),
                ])),
                IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: T.red),
                  onPressed: () { setState(() => _t.removeAt(i)); _save(); }),
              ]));
          })),
      );
}

// 2 ---------------------------------------------------------------- Classes
class ClassesScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const ClassesScreen({super.key, required this.db});
  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  late List<String> _c = ((widget.db['classes'] as List?) ?? []).map((e) => '$e').toList();
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    // Re-read and replace only the classes key. Writing the whole document
    // from the list copied when this screen opened is what made a deleted
    // item reappear.
    final mine = List<String>.from(_c);
    final ok = await Store.update('institute', (d) {
      d['classes'] = mine;
    });
    try {
      final fresh = await Api.loadAll();
      if (mounted && fresh['classes'] is List) {
        setState(() => _c = ((fresh['classes'] as List) ?? []).map((e) => '$e').toList());
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Classes saved' : 'Could not save'), behavior: SnackBarBehavior.floating));
  }

  void _add() {
    final c = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('New class'),
      content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Class or batch name')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () {
          if (c.text.trim().isEmpty) return;
          setState(() => _c.add(c.text.trim()));
          Navigator.pop(context); _save();
        }, child: const Text('Add')),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Classes'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add, backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.add), label: const Text('Add class')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
          children: List.generate(_c.length, (i) => Container(
            margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(14), decoration: T.card,
            child: Row(children: [
              Expanded(child: Text(_c[i], style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink))),
              IconButton(icon: const Icon(Icons.edit_outlined, size: 18, color: T.navy),
                onPressed: () {
                  // Renaming a class used to mean delete-and-retype, which
                  // also stranded every student already in it.
                  final e = TextEditingController(text: _c[i]);
                  showDialog(context: context, builder: (_) => AlertDialog(
                    title: const Text('Rename class'),
                    content: TextField(controller: e,
                        decoration: const InputDecoration(labelText: 'Class or batch name')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                      TextButton(onPressed: () {
                        if (e.text.trim().isEmpty) return;
                        setState(() => _c[i] = e.text.trim());
                        Navigator.pop(context); _save();
                      }, child: const Text('Save')),
                    ],
                  ));
                }),
              IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: T.red),
                onPressed: () { setState(() => _c.removeAt(i)); _save(); }),
            ])))),
      );
}

// 3 -------------------------------------------------------------- Fee heads
class FeeHeadsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const FeeHeadsScreen({super.key, required this.db});
  @override
  State<FeeHeadsScreen> createState() => _FeeHeadsScreenState();
}

class _FeeHeadsScreenState extends State<FeeHeadsScreen> {
  late List<Map<String, dynamic>> _h = (((widget.db['v2'] as Map?)?['feeHeads']) as List? ?? [])
      .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    v2['feeHeads'] = _h;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Fee heads saved' : 'Could not save'), behavior: SnackBarBehavior.floating));
  }

  void _add() {
    final n = TextEditingController();
    final a = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('New fee head'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: n, decoration: const InputDecoration(labelText: 'Name')),
        TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () {
          if (n.text.trim().isEmpty) return;
          setState(() => _h.add({
                'id': 'FH${DateTime.now().millisecondsSinceEpoch}',
                'name': n.text.trim(),
                'amt': num.tryParse(a.text) ?? 0,
                'disc': 0, 'fine': 0, 'paid': 0, 'cls': 'all',
              }));
          Navigator.pop(context); _save();
        }, child: const Text('Add')),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Fee Heads'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add, backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.add), label: const Text('Add fee head')),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
          children: List.generate(_h.length, (i) {
            final h = _h[i];
            return Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(14), decoration: T.card,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${h['name'] ?? ''}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                  Text('₹${h['amt'] ?? 0}', style: const TextStyle(fontSize: 11, color: T.dim)),
                ])),
                IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: T.red),
                  onPressed: () { setState(() => _h.removeAt(i)); _save(); }),
              ]));
          })),
      );
}

// 4 -------------------------------------------------------------- Late fine
class LateFineScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const LateFineScreen({super.key, required this.db});
  @override
  State<LateFineScreen> createState() => _LateFineScreenState();
}

class _LateFineScreenState extends State<LateFineScreen> {
  late final _perDay = TextEditingController(
      text: '${((widget.db['v2'] as Map?)?['latePerDay']) ?? 10}');
  late final _max = TextEditingController(
      text: '${((widget.db['v2'] as Map?)?['lateMax']) ?? 500}');
  bool _busy = false;

  @override
  void dispose() { _perDay.dispose(); _max.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    v2['latePerDay'] = num.tryParse(_perDay.text) ?? 10;
    v2['lateMax'] = num.tryParse(_max.text) ?? 500;
    v2['lateOn'] = true;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Late fine rule saved' : 'Could not save'), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Late Fine'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Rule', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 6),
            const Text('Fine is added automatically after the due date and resets next month.',
                style: TextStyle(fontSize: 12.5, color: T.dim, height: 1.5)),
            const SizedBox(height: 14),
            TextField(controller: _perDay, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Fine per day (₹)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _max, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Maximum fine (₹)', border: OutlineInputBorder())),
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save, backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.save_rounded), label: Text(_busy ? 'Saving…' : 'Save')),
      );
}

// 5 ---------------------------------------------------------------- Promote
class PromoteScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const PromoteScreen({super.key, required this.students, required this.db});
  @override
  State<PromoteScreen> createState() => _PromoteScreenState();
}

class _PromoteScreenState extends State<PromoteScreen> {
  String _from = '';
  String _to = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final c = ((widget.db['classes'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    _from = c.isEmpty ? '' : c.first;
    _to = c.isEmpty ? '' : c.first;
  }

  Future<void> _go() async {
    setState(() => _busy = true);
    final list = widget.students.map((s) => Map<String, dynamic>.from(s)).toList();
    var n = 0;
    for (final s in list) {
      if ('${s['cls']}' == _from) { s['cls'] = _to; n++; }
    }
    final ok = await Services.save('students', {'students': list});
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? '$n students moved to $_to' : 'Could not save'), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final c = ((widget.db['classes'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    return Scaffold(
      appBar: U.header(context, 'Promote Students'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
        U.card(child: Column(children: [
          DropdownButtonFormField<String>(value: _from.isEmpty ? null : _from,
            decoration: const InputDecoration(labelText: 'From class', border: OutlineInputBorder()),
            items: c.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (v) => setState(() => _from = v ?? '')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _to.isEmpty ? null : _to,
            decoration: const InputDecoration(labelText: 'To class', border: OutlineInputBorder()),
            items: c.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (v) => setState(() => _to = v ?? '')),
        ])),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: (_busy || _from.isEmpty || _to.isEmpty) ? null : _go,
        backgroundColor: T.navy, foregroundColor: Colors.white,
        icon: const Icon(Icons.arrow_upward_rounded), label: Text(_busy ? 'Moving…' : 'Promote')),
    );
  }
}

// 6 --------------------------------------------------------------- ID cards
class IdCardsScreen extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const IdCardsScreen({super.key, required this.students, required this.db});

  @override
  Widget build(BuildContext context) {
    final inst = (db['institute'] as Map?) ?? {};
    final name = '${inst['name'] ?? 'Sri Narayana Institute'}';
    return Scaffold(
      appBar: U.header(context, 'ID Cards'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: students.map((s) {
          return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE7ECF3))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.navy, letterSpacing: 0.5)),
              const Divider(height: 16, color: T.line),
              Row(children: [
                const Icon(Icons.qr_code_2_rounded, size: 54, color: T.ink),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s['name'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 3),
                  Text('${s['id']} · ${s['cls'] ?? ''}', style: const TextStyle(fontSize: 11, color: T.dim)),
                  Text('Roll ${s['roll'] ?? '—'}', style: const TextStyle(fontSize: 11, color: T.dim)),
                ])),
              ]),
            ]));
        }).toList()),
    );
  }
}

// 7 ---------------------------------------------------------- Notifications
class NotifyScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const NotifyScreen({super.key, required this.db});
  @override
  State<NotifyScreen> createState() => _NotifyScreenState();
}

class _NotifyScreenState extends State<NotifyScreen> {
  final _title = TextEditingController(text: 'Sri Narayana Institute');
  final _body = TextEditingController();
  String _cls = 'all';
  bool _busy = false;

  @override
  void dispose() { _title.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _send() async {
    if (_body.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final ok = await Services.sendPush(
      title: _title.text.trim(), body: _body.text.trim(),
      cls: _cls == 'all' ? null : _cls,
    );
    // Keep a copy in the content document too, so a student can open
    // Notifications later and read what was sent, not only the push banner.
    try {
      await Store.update('content', (data) {
        final list = List<dynamic>.from((data['notifs'] as List?) ?? []);
        final n = DateTime.now();
        list.insert(0, {
          'id': 'NT${n.millisecondsSinceEpoch}',
          'title': _title.text.trim(),
          'body': _body.text.trim(),
          'cls': _cls,
          'date':
              '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}',
        });
        data['notifs'] = list.length > 200 ? list.sublist(0, 200) : list;
      });
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Notification sent' : 'Push server did not answer'),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final c = ((widget.db['classes'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    return Scaffold(
      appBar: U.header(context, 'Send Notification'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
        U.card(child: Column(children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _body, maxLines: 4,
              decoration: const InputDecoration(labelText: 'Message', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _cls,
            decoration: const InputDecoration(labelText: 'Send to', border: OutlineInputBorder()),
            items: [const DropdownMenuItem(value: 'all', child: Text('Everyone')),
              ...c.map((x) => DropdownMenuItem(value: x, child: Text(x)))],
            onChanged: (v) => setState(() => _cls = v ?? 'all')),
        ])),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _send, backgroundColor: T.navy, foregroundColor: Colors.white,
        icon: const Icon(Icons.notifications_active_rounded),
        label: Text(_busy ? 'Sending…' : 'Send')),
    );
  }
}
