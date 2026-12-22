import 'backup.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'theme_live.dart';
import 'ui.dart';
import 'services.dart';
import 'notify.dart';
import 'api.dart';
import 'store.dart';
import 'locale.dart';

/// Seven more: Discounts, Payments, Reports, Backup, Theme, Language, Doubts.

// 1 ------------------------------------------------------------- Discounts
class DiscountsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const DiscountsScreen({super.key, required this.students, required this.db});
  @override
  State<DiscountsScreen> createState() => _DiscountsScreenState();
}

class _DiscountsScreenState extends State<DiscountsScreen> {
  Map<String, dynamic>? _sel;
  final _amt = TextEditingController();
  bool _busy = false;

  @override
  void dispose() { _amt.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_sel == null) return;
    final d = num.tryParse(_amt.text.trim());
    if (d == null) return;
    setState(() => _busy = true);
    final list = widget.students.map((s) => Map<String, dynamic>.from(s)).toList();
    for (final s in list) {
      if ('${s['id']}' == '${_sel!['id']}') {
        s['discount'] = d;
      }
    }
    final ok = await Services.save('students', {'students': list});
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Discount of ₹$d applied' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Discounts'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            DropdownButtonFormField<Map<String, dynamic>>(
              value: _sel, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Student', border: OutlineInputBorder()),
              items: widget.students.map((s) => DropdownMenuItem<Map<String, dynamic>>(
                value: s, child: Text('${s['name']} · ${s['id']}', overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (v) => setState(() => _sel = v)),
            const SizedBox(height: 12),
            TextField(controller: _amt, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Discount amount (₹)', border: OutlineInputBorder())),
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save, backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.percent_rounded), label: Text(_busy ? 'Saving…' : 'Apply')),
      );
}

// 2 -------------------------------------------------------------- Payments
class PaymentsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const PaymentsScreen({super.key, required this.students, required this.db});
  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  late List<Map<String, dynamic>> _s = widget.students
      .map((x) => Map<String, dynamic>.from(x))
      .toList();

  List<Map<String, dynamic>> get _pending {
    final out = <Map<String, dynamic>>[];
    for (final st in _s) {
      for (final p in ((st['payments'] as List?) ?? [])) {
        if (p is Map && '${p['status']}' == 'pending') {
          out.add({'sid': '${st['id']}', 'name': '${st['name']}', 'p': p});
        }
      }
    }
    return out;
  }

  /// Confirm or reject one pending payment. Confirming moves the amount into
  /// paidTotal and gives the payment a receipt number.
  Future<void> _settle(String sid, Map p, bool confirm) async {
    final n = DateTime.now();
    final ok = await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final st in list) {
        if (st is! Map || '${st['id']}' != sid) continue;
        final pays = List<dynamic>.from((st['payments'] as List?) ?? []);
        for (final q in pays) {
          if (q is Map && '${q['rc']}' == '${p['rc']}') {
            if (confirm) {
              q['status'] = 'paid';
              q['rc'] = 'RCP-${n.millisecondsSinceEpoch.toString().substring(7)}';
              final paid = (st['paidTotal'] is num)
                  ? (st['paidTotal'] as num).toDouble()
                  : 0.0;
              st['paidTotal'] = paid + ((q['amt'] as num?)?.toDouble() ?? 0);
            } else {
              q['status'] = 'rejected';
            }
          }
        }
        st['payments'] = pays;
      }
      d['students'] = list;
    });
    if (!mounted) return;
    if (ok) {
      final r = await Api.loadAll();
      if (r != null && mounted) {
        setState(() => _s = ((r['students'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    }
    if (!mounted) return;
    if (ok && confirm) {
      Notify.student(sid, 'Fee received',
          'Your payment of ₹${p['amt']} is confirmed. The receipt is in the app.');
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? (confirm ? 'Payment confirmed' : 'Payment rejected')
            : 'Could not save — check the connection'),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Map<String, dynamic>>[];
    for (final st in _s) {
      for (final p in ((st['payments'] as List?) ?? [])) {
        if (p is Map && '${p['status']}' != 'rejected') {
          rows.add({'sid': '${st['id']}', 'name': '${st['name']}', 'p': p});
        }
      }
    }
    final pending = _pending;
    return Scaffold(
      appBar: U.header(context, 'Payments'),
      backgroundColor: T.canvas,
      body: rows.isEmpty
          ? U.empty(Icons.account_balance_rounded, 'No Payments',
              'Fee payments will be listed here with receipt numbers.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              if (pending.isNotEmpty) ...[
                U.section('AWAITING YOUR CONFIRMATION'),
                ...pending.map((x) {
                  final p = x['p'] as Map;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: T.card,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text('${x['name']} · ${x['sid']}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ),
                          Text('₹${p['amt']}',
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: T.navy)),
                        ]),
                        const SizedBox(height: 4),
                        Text('${p['mode'] ?? 'UPI'} · ${p['date'] ?? ''} · ${p['rc'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _settle('${x['sid']}', p, false),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: T.red,
                                  side: BorderSide(color: T.red.withOpacity(0.4)),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10))),
                              child: const Text('REJECT'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _settle('${x['sid']}', p, true),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: T.green,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10))),
                              child: const Text('CONFIRM'),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  );
                }),
              ],
              U.section('ALL PAYMENTS'),
              ...rows.map((x) {
                final p = x['p'] as Map;
                final pend = '${p['status']}' == 'pending';
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${x['name']}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: T.ink)),
                            Text('${p['mode'] ?? ''} · ${p['date'] ?? ''} · ${p['rc'] ?? ''}',
                                style: const TextStyle(fontSize: 11, color: T.dim)),
                          ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('₹${p['amt']}',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: pend ? const Color(0xFFE0912B) : T.green)),
                      if (pend)
                        const Text('Awaiting',
                            style: TextStyle(fontSize: 9.5, color: Color(0xFFE0912B))),
                    ]),
                  ]),
                );
              }),
            ]),
    );
  }
}
// 3 --------------------------------------------------------------- Reports
class ReportsScreen2 extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const ReportsScreen2({super.key, required this.students, required this.db});

  double _due(Map<String, dynamic> s) {
    final m = (s['mfee'] is num) ? (s['mfee'] as num).toDouble() : 1200.0;
    final p = (s['paidTotal'] is num) ? (s['paidTotal'] as num).toDouble() : 0.0;
    final d = (s['discount'] is num) ? (s['discount'] as num).toDouble() : 0.0;
    final v = m - d - p;
    return v > 0 ? v : 0.0;
  }

  @override
  Widget build(BuildContext context) {
    double total = 0, due = 0;
    for (final s in students) {
      total += (s['mfee'] is num) ? (s['mfee'] as num).toDouble() : 1200.0;
      due += _due(s);
    }
    return Scaffold(
      appBar: U.header(context, 'Reports'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
        U.card(child: Column(children: [
          U.kv('Students', '${students.length}'),
          U.kv('Monthly fee total', '₹${total.toStringAsFixed(0)}'),
          U.kv('Collected', '₹${(total - due).toStringAsFixed(0)}'),
          U.kv('Outstanding', '₹${due.toStringAsFixed(0)}'),
        ])),
        U.card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('By class', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: T.ink)),
          const SizedBox(height: 10),
          ...(() {
            final byCls = <String, List<Map<String, dynamic>>>{};
            for (final s in students) {
              byCls.putIfAbsent('${s['cls'] ?? '—'}', () => []).add(s);
            }
            return byCls.entries.map((e) {
              final d = e.value.fold<double>(0, (a, s) => a + _due(s));
              return U.kv(e.key, '${e.value.length} students · ₹${d.toStringAsFixed(0)} due');
            });
          })(),
        ])),
      ]),
    );
  }
}

// 4 ---------------------------------------------------------------- Backup
class BackupScreen2 extends StatefulWidget {
  final Map<String, dynamic> db;
  const BackupScreen2({super.key, required this.db});
  @override
  State<BackupScreen2> createState() => _BackupScreen2State();
}

class _BackupScreen2State extends State<BackupScreen2> {
  String _state = 'Not checked';
  bool _busy = false;

  /// Downloads the whole database as one JSON file, so the office always has
  /// a copy it can keep outside the app.
  Future<void> _download() async {
    setState(() { _busy = true; });
    try {
      final all = await Api.loadAll();
      final stamp = DateTime.now()
          .toIso8601String()
          .substring(0, 10);
      final name = 'SNI-Backup-$stamp.json';
      final path = await Backup.saveJson(name, jsonEncode(all));
      if (!mounted) return;
      setState(() { _busy = false; });
      if (path == null) {
        _msg('Could not write the file');
        return;
      }
      await Backup.share(path, name);
      if (!mounted) return;
      _msg('Backup saved as $name');
    } catch (e) {
      if (!mounted) return;
      setState(() { _busy = false; });
      _msg('Could not make the backup');
    }
  }

  /// Picks a JSON file the office saved earlier and puts the data back.
  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    final f = picked?.files.single;
    if (f == null) return;
    String? text;
    if (f.bytes != null) {
      text = utf8.decode(f.bytes!);
    } else if (f.path != null) {
      text = await File(f.path!).readAsString();
    }
    if (text == null || text.trim().isEmpty) {
      _msg('That file was empty');
      return;
    }
    Map<String, dynamic> data;
    try {
      final j = jsonDecode(text);
      if (j is! Map) {
        _msg('That is not a backup file');
        return;
      }
      data = Map<String, dynamic>.from(j);
    } catch (_) {
      _msg('That file is damaged');
      return;
    }

    setState(() { _busy = true; });
    var ok = true;
    for (final key in data.keys) {
      final v = data[key];
      if (v is Map) {
        ok = await Services.save(key, Map<String, dynamic>.from(v)) && ok;
      }
    }
    if (!mounted) return;
    setState(() { _busy = false; });
    _msg(ok ? 'Backup restored' : 'Partly restored - check the connection');
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));

  Future<void> _check() async {
    setState(() { _busy = true; _state = 'Checking…'; });
    final ok = await Services.workerAlive();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _state = ok ? 'Server reachable' : 'Server not reachable';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Backup'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Where your data lives',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 10),
            U.kv('Students', '${((widget.db['students'] as List?) ?? []).length} records'),
            U.kv('Notices', '${((widget.db['notices'] as List?) ?? []).length}'),
            U.kv('Gallery', '${((widget.db['gallery'] as List?) ?? []).length}'),
            U.kv('Database', 'Firebase'),
            U.kv('Files', 'Cloudinary'),
            U.kv('Auto delete', 'Never'),
            U.kv('Server check', _state),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, height: 46,
              child: OutlinedButton(
                onPressed: _busy ? null : _check,
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text(_busy ? 'CHECKING…' : 'CHECK SERVER'))),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, height: 46,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _download,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('DOWNLOAD BACKUP (JSON)'),
                style: ElevatedButton.styleFrom(backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, height: 46,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _upload,
                icon: const Icon(Icons.upload_rounded, size: 18),
                label: const Text('RESTORE FROM JSON'),
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
          ])),
        ]),
      );
}

// 5 ----------------------------------------------------------------- Theme
class ThemeScreen extends StatefulWidget {
  const ThemeScreen({super.key});
  @override
  State<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends State<ThemeScreen> {
  String _sel = 'Navy';
  static const _themes = [
    ['Navy', Color(0xFF1B3A5C)],
    ['Forest', Color(0xFF1F4D3A)],
    ['Wine', Color(0xFF5C1B2E)],
    ['Slate', Color(0xFF37414F)],
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Theme'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choose a colour', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 14),
            ..._themes.map((t) => InkWell(
              onTap: () async {
                setState(() => _sel = t[0] as String);
                await LiveTheme.set(t[0] as String);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('${t[0]} theme applied'),
                    behavior: SnackBarBehavior.floating));
              },
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Container(width: 34, height: 34, decoration: BoxDecoration(color: t[1] as Color, shape: BoxShape.circle)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(t[0] as String, style: const TextStyle(fontSize: 14, color: T.ink))),
                  Icon(_sel == t[0] ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      size: 20, color: _sel == t[0] ? T.navy : const Color(0xFFCBD5E1)),
                ]))),
            ),
          ])),
        ]),
      );
}

// 6 -------------------------------------------------------------- Language
class AdminLanguageScreen extends StatefulWidget {
  const AdminLanguageScreen({super.key});
  @override
  State<AdminLanguageScreen> createState() => _AdminLanguageScreenState();
}

class _AdminLanguageScreenState extends State<AdminLanguageScreen> {
  static const _langs = [['English', 'en']];
  String get _sel => AppLang.code;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Language'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choose language', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 14),
            ..._langs.map((l) => InkWell(
              onTap: () { AppLang.set(l[1]); setState(() {}); },
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(child: Text(l[0], style: const TextStyle(fontSize: 14, color: T.ink))),
                  Icon(_sel == l[1] ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      size: 20, color: _sel == l[1] ? T.navy : const Color(0xFFCBD5E1)),
                ]))),
            ),
          ])),
        ]),
      );
}

// 7 ---------------------------------------------------------------- Doubts
class AnswerDoubtsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AnswerDoubtsScreen({super.key, required this.db});
  @override
  State<AnswerDoubtsScreen> createState() => _AnswerDoubtsScreenState();
}

class _AnswerDoubtsScreenState extends State<AnswerDoubtsScreen> {
  late List<Map<String, dynamic>> _d = ((widget.db['doubts'] as List?) ?? [])
      .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    // Patch only the doubts key on a fresh copy. Rebuilding the whole document
    // from widget.db wrote back a stale snapshot and could undo anything the
    // office had changed since this screen opened.
    final ok = await Store.update('content', (d) => d['doubts'] = _d);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Answer saved' : 'Could not save'), behavior: SnackBarBehavior.floating));
  }

  void _answer(int i) {
    final m = _d[i];
    final c = TextEditingController(text: '${m['a'] ?? m['answer'] ?? ''}');
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('Answer the doubt'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${m['q'] ?? m['question'] ?? ''}', style: const TextStyle(fontSize: 13, color: T.ink)),
        const SizedBox(height: 12),
        TextField(controller: c, maxLines: 4, decoration: const InputDecoration(labelText: 'Your answer', border: OutlineInputBorder())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () async {
          setState(() => _d[i]['a'] = c.text.trim());
          final sid = '${_d[i]['sid'] ?? ''}';
          Navigator.pop(context);
          await _save();
          if (sid.isNotEmpty) {
            Notify.student(sid, 'Your doubt was answered',
                'Open Doubts in the app to read the reply.');
          }
        }, child: const Text('Save')),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Answer Doubts'),
        backgroundColor: T.canvas,
        body: _d.isEmpty
            ? U.empty(Icons.help_outline_rounded, 'No Doubts',
                'Student questions will appear here for you to answer.')
            : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                children: List.generate(_d.length, (i) {
                  final m = _d[i];
                  final ans = '${m['a'] ?? m['answer'] ?? ''}';
                  return Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14), decoration: T.card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${m['q'] ?? m['question'] ?? 'Question'}',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: T.ink))),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: ans.isEmpty ? T.amber : T.greenSoft, borderRadius: BorderRadius.circular(6)),
                          child: Text(ans.isEmpty ? 'Pending' : 'Answered',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                                  color: ans.isEmpty ? const Color(0xFFE0912B) : T.green))),
                      ]),
                      if (ans.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8),
                        child: Text(ans, style: const TextStyle(fontSize: 12, color: Color(0xFF5A6577), height: 1.5))),
                      const SizedBox(height: 8),
                      Row(children: [
                        TextButton(onPressed: () => _answer(i),
                          child: Text(ans.isEmpty ? 'Answer' : 'Edit answer')),
                        const Spacer(),
                        // Doubts had no way out of the list, so answered ones
                        // sat there for ever.
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: T.red),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                      title: const Text('Remove this doubt?'),
                                      content: const Text('It will disappear for the student too.'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                        TextButton(onPressed: () => Navigator.pop(context, true),
                                            child: const Text('Remove', style: TextStyle(color: T.red))),
                                      ],
                                    ));
                            if (ok != true) return;
                            setState(() => _d.removeAt(i));
                            await _save();
                          },
                        ),
                      ]),
                    ]));
                })),
      );
}
