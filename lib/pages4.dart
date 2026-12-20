import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';
import 'store.dart';
import 'api.dart';
import 'session.dart';

/// PTM, Surveys, Events, Change Password, Side Menu, Admission Card.

class PtmScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const PtmScreen({super.key, required this.student, required this.db});
  @override
  State<PtmScreen> createState() => _PtmScreenState();
}

class _PtmScreenState extends State<PtmScreen> {
  late Map<String, String> _slot = Map<String, String>.fromEntries(
      (((widget.student['ptmSlot'] as Map?) ?? {}).entries)
          .map((e) => MapEntry('${e.key}', '${e.value}')));

  Future<void> _pick(String id, String slot) async {
    setState(() => _slot[id] = slot);
    final sid = '${widget.student['id']}';
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final x in list) {
        if (x is Map && '${x['id']}' == sid) x['ptmSlot'] = _slot;
      }
      d['students'] = list;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final list = ((v2['ptm'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Parent-Teacher Meeting'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.groups_rounded, 'No PTM Scheduled',
              'Parent-teacher meeting dates will appear here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('MEETINGS'),
              ...list.map((m) {
                final id = '${m['id'] ?? m['title'] ?? ''}';
                final mine = _slot[id] ?? '';
                final slots = ((m['slots'] as List?) ?? ['10:00 AM', '11:00 AM', '12:00 PM'])
                    .map((e) => '$e').toList();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['title']}',
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                    Text('${m['note'] ?? ''}',
                        style: const TextStyle(fontSize: 11.5, color: T.dim, height: 1.5)),
                    if (mine.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Your time: $mine',
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w700, color: T.green)),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: slots.map((sl) {
                        final on = mine == sl;
                        return OutlinedButton(
                          onPressed: () => _pick(id, sl),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: on ? T.green : T.dim,
                              side: BorderSide(
                                  color: on ? T.green : const Color(0xFFE3E8F0))),
                          child: Text(on ? '✓ $sl' : sl),
                        );
                      }).toList(),
                    ),
                  ]),
                );
              }),
            ]),
    );
  }
}

class SurveysScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const SurveysScreen({super.key, required this.student, required this.db});
  @override
  State<SurveysScreen> createState() => _SurveysScreenState();
}

class _SurveysScreenState extends State<SurveysScreen> {
  late Map<String, String> _ans = Map<String, String>.from(
      Map<String, String>.fromEntries(
          (((widget.student['surveyAns'] as Map?) ?? {}).entries)
              .map((e) => MapEntry('${e.key}', '${e.value}'))));

  Future<void> _answer(String id, String text) async {
    setState(() => _ans[id] = text);
    final sid = '${widget.student['id']}';
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final x in list) {
        if (x is Map && '${x['id']}' == sid) x['surveyAns'] = _ans;
      }
      d['students'] = list;
    });
  }

  void _ask(Map<String, dynamic> sv) {
    final id = '${sv['id'] ?? sv['title'] ?? ''}';
    final c = TextEditingController(text: _ans[id] ?? '');
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              title: Text('${sv['title']}'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${sv['body'] ?? ''}',
                    style: const TextStyle(fontSize: 12.5, color: T.dim, height: 1.5)),
                const SizedBox(height: 12),
                TextField(
                    controller: c,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'Your answer', border: OutlineInputBorder())),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _answer(id, c.text.trim());
                    },
                    child: const Text('Submit')),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final list = ((v2['surveys'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Surveys'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.checklist_rounded, 'No Surveys',
              'Surveys from the institute will appear here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('FROM THE SCHOOL'),
              ...list.map((sv) {
                final id = '${sv['id'] ?? sv['title'] ?? ''}';
                final mine = _ans[id] ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${sv['title']}',
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                    Text('${sv['body'] ?? ''}',
                        style: const TextStyle(fontSize: 11.5, color: T.dim, height: 1.5)),
                    if (mine.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Your answer: $mine',
                          style: const TextStyle(fontSize: 11.5, color: T.green)),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                          onPressed: () => _ask(sv),
                          child: Text(mine.isEmpty ? 'Answer' : 'Change answer')),
                    ),
                  ]),
                );
              }),
            ]),
    );
  }
}

class EventsScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const EventsScreen({super.key, required this.student, required this.db});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  late Map<String, String> _rsvp = Map<String, String>.from(
      ((widget.student['rsvp'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v')));

  Future<void> _set(String id, String v) async {
    setState(() => _rsvp[id] = v);
    final sid = '${widget.student['id']}';
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final x in list) {
        if (x is Map && '${x['id']}' == sid) x['rsvp'] = _rsvp;
      }
      d['students'] = list;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v2 = (widget.db['v2'] as Map?) ?? {};
    final list = ((v2['events'] as List?) ?? []).whereType<Map>().toList();
    return Scaffold(
      appBar: U.header(context, 'Events'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.event_rounded, 'No Events', 'Institute events will appear here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('SCHOOL EVENTS'),
              ...list.map((e) {
                final id = '${e['id'] ?? e['title'] ?? ''}';
                final mine = _rsvp[id] ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['title']}',
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                    Text('${e['body'] ?? ''}',
                        style: const TextStyle(fontSize: 11.5, color: T.dim, height: 1.5)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _set(id, 'yes'),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: mine == 'yes' ? T.green : T.dim,
                              side: BorderSide(
                                  color: mine == 'yes' ? T.green : const Color(0xFFE3E8F0))),
                          child: Text(mine == 'yes' ? '✓ Going' : 'I will attend'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _set(id, 'no'),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: mine == 'no' ? T.red : T.dim,
                              side: BorderSide(
                                  color: mine == 'no' ? T.red : const Color(0xFFE3E8F0))),
                          child: Text(mine == 'no' ? '✓ Not going' : 'Cannot attend'),
                        ),
                      ),
                    ]),
                  ]),
                );
              }),
            ]),
    );
  }
}

Widget _list(List list, String titleKey, String bodyKey) {
  return SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
    child: Column(
      children: list.map((x) {
        final m = (x is Map) ? Map<String, dynamic>.from(x) : <String, dynamic>{};
        return U.card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${m[titleKey] ?? ''}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, color: T.ink)),
              if ('${m[bodyKey] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text('${m[bodyKey]}',
                    style: const TextStyle(
                        fontSize: 12.5, color: Color(0xFF5A6577), height: 1.5)),
              ],
              const SizedBox(height: 8),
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
  );
}

class ChangePasswordScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ChangePasswordScreen({super.key, required this.student, required this.db});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _cur = TextEditingController();
  final _nw = TextEditingController();
  final _cf = TextEditingController();
  bool _hide = true;

  Future<void> _save() async {
    final cur = _cur.text.trim();
    final nw = _nw.text;
    final cf = _cf.text;
    String? err;
    final stored = '${widget.student['pin'] ?? ''}'.trim();
    final curOk = stored.startsWith('p1\$')
        ? stored == Api.hashPin(cur)
        : stored == cur;
    if (cur.isEmpty || nw.isEmpty || cf.isEmpty) {
      err = 'Please fill all three fields';
    } else if (!curOk) {
      err = 'The current password is wrong';
    } else if (nw != cf) {
      err = 'The new password does not match';
    }
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err), behavior: SnackBarBehavior.floating));
      return;
    }
    final sid = '${widget.student['id']}';
    final ok = await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final s in list) {
        if (s is Map && '${s['id']}' == sid) {
          s['pin'] = Api.hashPin(nw);
        }
      }
      d['students'] = list;
    });
    if (!mounted) return;
    if (ok) {
      await Session.save(sid, nw);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Password changed'), behavior: SnackBarBehavior.floating));
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not update. Please try again.'),
          behavior: SnackBarBehavior.floating));
    }
  }

  Widget _field(TextEditingController c, String hint) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFBFCFE),
          border: Border.all(color: const Color(0xFFE3E8F0)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          controller: c,
          obscureText: _hide,
          style: const TextStyle(fontSize: 14, color: T.ink),
          decoration: InputDecoration(
            icon: const Icon(Icons.lock_outline, size: 18, color: Color(0xFF94A3B8)),
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFA9B2C1), fontSize: 14),
            border: InputBorder.none,
            suffixIcon: IconButton(
              icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 18, color: const Color(0xFF94A3B8)),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Change Password'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        child: U.card(
          pad: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Change Password',
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800, color: T.ink)),
              const SizedBox(height: 6),
              const Text('Protect your account by using a strong password.',
                  style: TextStyle(fontSize: 12.5, color: T.dim, height: 1.55)),
              const SizedBox(height: 18),
              _field(_cur, 'Current Password'),
              _field(_nw, 'New Password'),
              _field(_cf, 'Confirm New Password'),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Text('UPDATE PASSWORD',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdmissionCardScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const AdmissionCardScreen({super.key, required this.student, required this.db});

  String g(String k) => '${student[k] ?? ''}';

  @override
  Widget build(BuildContext context) {
    final inst = (db['institute'] as Map?) ?? {};
    final instName = '${inst['name'] ?? 'Sri Narayana Institute'}';
    final photo = g('photo');
    final ini = g('name').trim().isEmpty
        ? '•'
        : g('name').trim().split(RegExp(r'\s+')).take(2).map((x) => x[0]).join().toUpperCase();

    return Scaffold(
      appBar: U.header(context, 'Admission Card'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7ECF3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                        color: Color(0xFFFBF1D8), shape: BoxShape.circle),
                    child: const Icon(Icons.school_rounded,
                        color: Color(0xFFC99A2E), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(instName.toUpperCase(),
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: T.navy,
                                letterSpacing: 0.4)),
                        const SizedBox(height: 3),
                        const Text('ADMISSION CARD',
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF98A2B3),
                                letterSpacing: 1.2)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: T.line),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: const Color(0xFFE8EEF6),
                    backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                    child: photo.isEmpty
                        ? Text(ini,
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: T.navy))
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g('name').toUpperCase(),
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: T.ink,
                                height: 1.3)),
                        const SizedBox(height: 4),
                        Text('${g('cls')}${g('batch').isEmpty ? '' : ' · Batch ${g('batch')}'}',
                            style: const TextStyle(fontSize: 11.5, color: T.dim)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: T.line),
              U.kv('Student ID', g('id')),
              U.kv('Admission No', g('admissionNo').isEmpty ? g('id') : g('admissionNo')),
              U.kv('Course', g('course')),
              U.kv('Batch Timing', g('batchTime')),
              U.kv('Joining Date', niceDate(g('join'))),
              U.kv('Date of Birth', niceDate(g('dob'))),
              U.kv("Father's Name", g('father')),
              U.kv("Mother's Name", g('mother')),
              U.kv('Phone', g('phone')),
              U.kv('Address', g('address')),
              const Divider(height: 24, color: T.line),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      Icon(Icons.qr_code_2_rounded, size: 56, color: T.ink),
                      const SizedBox(height: 4),
                      Text(g('id'),
                          style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B))),
                    ],
                  ),
                  Column(
                    children: [
                      Container(width: 120, height: 1, color: const Color(0xFF94A3B8)),
                      const SizedBox(height: 5),
                      const Text('Authorised Signatory',
                          style: TextStyle(fontSize: 9.5, color: Color(0xFF64748B))),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
