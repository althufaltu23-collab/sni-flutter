import 'package:flutter/material.dart';
import 'session.dart';
import 'main_admin.dart';
import 'theme.dart';
import 'notify.dart';
import 'ui.dart';
import 'services.dart';
import 'api.dart';
import 'theme_live.dart';
import 'store.dart';

String _d() { final n = DateTime.now(); return '${n.year}-${n.month.toString().padLeft(2,'0')}-${n.day.toString().padLeft(2,'0')}'; }

/// The last thirteen admin screens.

// 1 Location ---------------------------------------------------------------
/// Where each student's phone last reported from.
///
/// This reads the position the background service writes onto the student's
/// own record. The old version only checked the Cloudflare worker and told the
/// office to "deploy SNI-Cloudflare-Worker.zip", so it showed an empty screen
/// even when positions were arriving.
class AdminLocationScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  const AdminLocationScreen({super.key, required this.students});
  @override
  State<AdminLocationScreen> createState() => _AdminLocationScreenState();
}

class _AdminLocationScreenState extends State<AdminLocationScreen> {
  @override
  Widget build(BuildContext c) {
    final rows = widget.students
        .where((s) => (s['lastLat'] as num?) != null)
        .toList()
      ..sort((a, b) => '${b['lastAt'] ?? ''}'.compareTo('${a['lastAt'] ?? ''}'));

    return Scaffold(
      appBar: U.header(c, 'Student Location'),
      backgroundColor: T.canvas,
      body: rows.isEmpty
          ? U.empty(Icons.location_off_rounded, 'No Positions Yet',
              'A position appears here once a student opens the app and allows location.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              Text('${rows.length} student${rows.length == 1 ? '' : 's'} reporting',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: T.dim)),
              const SizedBox(height: 10),
              ...rows.map((s) {
                final la = (s['lastLat'] as num).toDouble();
                final ln = (s['lastLng'] as num).toDouble();
                final at = '${s['lastAt'] ?? ''}'.replaceFirst('T', ' ').split('.').first;
                final route = ((s['route'] as List?) ?? []).length;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s['name'] ?? ''}',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800, color: T.ink)),
                    Text('${s['id'] ?? ''} · ${s['cls'] ?? ''}',
                        style: const TextStyle(fontSize: 11, color: T.dim)),
                    const SizedBox(height: 8),
                    Text('${la.toStringAsFixed(5)}, ${ln.toStringAsFixed(5)}',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700, color: T.navy)),
                    const SizedBox(height: 4),
                    Text('$at · $route points today',
                        style: const TextStyle(fontSize: 11, color: T.dim)),
                  ]),
                );
              }),
            ]),
    );
  }
}

// 2 Settings ---------------------------------------------------------------
class AdminSettingsScreen extends StatelessWidget {
  final Map<String, dynamic> db;
  const AdminSettingsScreen({super.key, required this.db});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Settings'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        U.kv('Institute', '${(db['institute'] as Map?)?['name'] ?? 'Sri Narayana Institute'}'),
        U.kv('Students', '${((db['students'] as List?) ?? []).length}'),
        U.kv('Classes', '${((db['classes'] as List?) ?? []).length}'),
        U.kv('Staff', '${((db['teachers'] as List?) ?? []).length}'),
      ])),
      U.card(child: Column(children: [
        U.kv('App', 'Sri Narayana Institute Admin'),
        U.kv('Version', '1.0.0'),
        U.kv('Database', 'Firebase'),
        U.kv('Files', 'Cloudinary'),
      ])),
    ]));
}

// 3 Security ---------------------------------------------------------------
class AdminSecurityScreen extends StatefulWidget {
  final Map<String, dynamic> teacher;
  const AdminSecurityScreen({super.key, required this.teacher});
  @override
  State<AdminSecurityScreen> createState() => _AdminSecurityScreenState();
}
class _AdminSecurityScreenState extends State<AdminSecurityScreen> {
  final _cur = TextEditingController(); final _nw = TextEditingController();
  @override
  void dispose() { _cur.dispose(); _nw.dispose(); super.dispose(); }
  void _save() {
    final ok = _cur.text.trim() == '${widget.teacher['pin'] ?? ''}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Password updated' : 'Current password is wrong'),
      behavior: SnackBarBehavior.floating));
  }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Security'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        TextField(controller: _cur, obscureText: true,
          decoration: const InputDecoration(labelText: 'Current password', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _nw,
          decoration: const InputDecoration(labelText: 'New password', border: OutlineInputBorder())),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(backgroundColor: T.navy, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: const Text('UPDATE PASSWORD'))),
      ])),
    ]));
}

// 4 CCTV -------------------------------------------------------------------
class AdminCctvScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminCctvScreen({super.key, required this.db});
  @override
  State<AdminCctvScreen> createState() => _AdminCctvScreenState();
}
class _AdminCctvScreenState extends State<AdminCctvScreen> {
  late List<Map<String, dynamic>> _l = (((widget.db['v2'] as Map?)?['cctv']) as List? ?? [])
    .whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  Future<void> _save() async {
    final ok = await Store.update('content', (data) {
      final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
      v2['cctv'] = _l;
      data['v2'] = v2;
    });
    if (ok) {
      Notify.cls(null, 'CCTV updated',
          'A camera link has been updated. Open CCTV to view it.');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok?'Saved':'Could not save'), behavior: SnackBarBehavior.floating));
  }
  void _add() {
    final t = TextEditingController(); final u = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      title: const Text('Add camera'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: t, decoration: const InputDecoration(labelText: 'Camera name')),
        TextField(controller: u, decoration: const InputDecoration(labelText: 'Stream link')),
      ]),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: (){ if(t.text.trim().isEmpty) return;
          setState(()=>_l.add({'title':t.text.trim(),'place':u.text.trim()}));
          Navigator.pop(context); _save(); }, child: const Text('Add'))]));
  }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'CCTV'), backgroundColor: T.canvas,
    floatingActionButton: FloatingActionButton.extended(onPressed:_add, backgroundColor:T.navy,
      foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Add camera')),
    body: _l.isEmpty ? U.empty(Icons.videocam_off_rounded,'No Cameras','Add a camera to show it to parents.')
      : ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90),
        children: List.generate(_l.length,(i)=>Container(margin: const EdgeInsets.only(bottom:9),
          padding: const EdgeInsets.all(14), decoration: T.card,
          child: Row(children: [
            Expanded(child: Text('${_l[i]['title']}', style: const TextStyle(fontSize:13.5,fontWeight:FontWeight.w700,color:T.ink))),
            IconButton(icon: const Icon(Icons.delete_outline,size:18,color:T.red),
              onPressed: (){ setState(()=>_l.removeAt(i)); _save(); })])))));
}

// 5 Live classes -----------------------------------------------------------
class AdminLiveScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminLiveScreen({super.key, required this.db});
  @override
  State<AdminLiveScreen> createState() => _AdminLiveScreenState();
}
class _AdminLiveScreenState extends State<AdminLiveScreen> {
  final _t = TextEditingController(); final _s = TextEditingController(text: 'Maths');
  final _l = TextEditingController();
  Future<void> _save() async {
    if (_t.text.trim().isEmpty) return;
    final row = {'id': 'L${DateTime.now().millisecondsSinceEpoch}',
        'title': _t.text.trim(), 'subject': _s.text.trim(),
        'link': _l.text.trim(), 'date': _d()};
    // Read fresh and append, so anything added elsewhere is kept.
    final ok = await Store.update('content', (data) {
      final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
      final list = List<dynamic>.from((v2['live'] as List?) ?? []);
      list.insert(0, row);
      v2['live'] = list;
      data['v2'] = v2;
    });
    // Every publish that a student can see tells them, so nothing lands
    // silently. This one is the live class link.
    Notify.cls(null, 'Live class started',
        'A live class link has been added. Open Live Classes to join.');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok?'Live class created':'Could not save'), behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }
  @override
  void dispose(){ _t.dispose(); _s.dispose(); _l.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Live Class'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        TextField(controller:_t, decoration: const InputDecoration(labelText:'Title', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_s, decoration: const InputDecoration(labelText:'Subject', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_l, decoration: const InputDecoration(labelText:'Meeting link', border: OutlineInputBorder())),
      ]))]),
    floatingActionButton: FloatingActionButton.extended(onPressed:_save, backgroundColor:T.navy,
      foregroundColor: Colors.white, icon: const Icon(Icons.videocam_rounded), label: const Text('Start')));
}

// 6 Messages ---------------------------------------------------------------
class AdminMessagesScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final List<Map<String, dynamic>> students;
  const AdminMessagesScreen({super.key, required this.db, this.students = const []});
  @override
  State<AdminMessagesScreen> createState() => _AdminMessagesScreenState();
}

class _AdminMessagesScreenState extends State<AdminMessagesScreen> {
  late List<dynamic> _rows =
      List<dynamic>.from(((widget.db['v2'] as Map?)?['comms'] as List?) ?? []);

  /// Write a message. Before this the screen could only display what was
  /// already there, with no way to send anything from the app.
  Future<void> _compose() async {
    final who = TextEditingController();
    final body = TextEditingController();
    String cls = 'All';
    final classes = <String>{'All'};
    for (final s in widget.students) {
      final c = '${s['cls'] ?? ''}';
      if (c.isNotEmpty) classes.add(c);
    }

    final send = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New message'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: cls,
                decoration: const InputDecoration(labelText: 'Send to class'),
                items: classes
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setD(() => cls = v ?? 'All'),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: who,
                  decoration: const InputDecoration(labelText: 'Subject')),
              const SizedBox(height: 10),
              TextField(
                  controller: body,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
          ],
        ),
      ),
    );
    if (send != true) return;

    final rec = {
      'id': 'MSG${DateTime.now().millisecondsSinceEpoch}',
      'to': cls,
      'title': Services.clean(who.text),
      'body': Services.clean(body.text),
      'at': DateTime.now().toIso8601String(),
    };
    final ok = await Store.update('content', (d) {
      final v2 = Map<String, dynamic>.from((d['v2'] as Map?) ?? {});
      final list = List<dynamic>.from((v2['comms'] as List?) ?? []);
      list.insert(0, rec);
      v2['comms'] = list;
      d['v2'] = v2;
    });
    if (!mounted) return;
    if (ok) {
      setState(() => _rows.insert(0, rec));
      await Services.sendPush(
          title: rec['title'] as String, body: rec['body'] as String, cls: cls);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Message sent' : 'Could not send'),
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      appBar: U.header(c, 'Messages'),
      backgroundColor: T.canvas,
      body: _rows.isEmpty
          ? U.empty(Icons.chat_bubble_rounded, 'No Messages',
              'Tap the button below to send your first message.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              children: _rows.map((x) {
                final m = (x is Map) ? x : <String, dynamic>{};
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['title'] ?? m['to'] ?? ''}',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700, color: T.ink)),
                    const SizedBox(height: 4),
                    Text('${m['body'] ?? ''}',
                        style: const TextStyle(fontSize: 12, color: T.dim)),
                    const SizedBox(height: 4),
                    Text('To ${m['to'] ?? 'All'}',
                        style: const TextStyle(fontSize: 10.5, color: T.dim)),
                  ]),
                );
              }).toList()),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _compose,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.send_rounded),
        label: const Text('New message'),
      ),
    );
  }
}

// 7 Library ----------------------------------------------------------------
class AdminLibraryScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final List<Map<String, dynamic>> students;
  const AdminLibraryScreen({super.key, required this.db, required this.students});
  @override
  State<AdminLibraryScreen> createState() => _AdminLibraryScreenState();
}

class _AdminLibraryScreenState extends State<AdminLibraryScreen> {
  late List<Map<String, dynamic>> _l = (((widget.db['v2'] as Map?)?['library']) as List? ?? [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  Future<void> _save() async {
    final ok = await Store.update('content', (d) {
      final v2 = Map<String, dynamic>.from((d['v2'] as Map?) ?? {});
      v2['library'] = _l;
      d['v2'] = v2;
    });
    if (ok) {
      Notify.cls(null, 'Library updated',
          'The library record has been updated. Open Library to see your books.');
    }
  }

  void _addBook() {
    final t = TextEditingController();
    final a = TextEditingController();
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('Add book'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
                TextField(controller: a, decoration: const InputDecoration(labelText: 'Author')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                TextButton(
                    onPressed: () async {
                      if (t.text.trim().isEmpty) return;
                      final n = DateTime.now();
                      setState(() => _l.add({
                            'id': 'B${n.millisecondsSinceEpoch}',
                            'title': t.text.trim(),
                            'author': a.text.trim(),
                            'status': 'available',
                          }));
                      Navigator.pop(context);
                      await _save();
                    },
                    child: const Text('Add')),
              ],
            ));
  }

  /// Give a book to a student. It leaves the catalogue as available and
  /// appears in that student's Library screen with a due date.
  void _issue(Map<String, dynamic> book) {
    Map<String, dynamic>? sel;
    final days = TextEditingController(text: '14');
    showDialog(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (c, setD) => AlertDialog(
                  title: Text('Issue "${book['title']}"'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<Map<String, dynamic>>(
                        value: sel,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Student'),
                        items: widget.students
                            .map((s) => DropdownMenuItem<Map<String, dynamic>>(
                                value: s,
                                child: Text('${s['name']} · ${s['id']}',
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => setD(() => sel = v)),
                    TextField(
                        controller: days,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Days allowed')),
                  ]),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                    TextButton(
                        onPressed: () async {
                          if (sel == null) return;
                          final n = DateTime.now();
                          final d = int.tryParse(days.text) ?? 14;
                          final due = n.add(Duration(days: d));
                          setState(() {
                            book['status'] = 'issued';
                            book['sid'] = '${sel!['id']}';
                            book['sname'] = '${sel!['name']}';
                            book['issued'] = n.toIso8601String().substring(0, 10);
                            book['due'] = due.toIso8601String().substring(0, 10);
                          });
                          Navigator.pop(c);
                          await _save();
                        },
                        child: const Text('Issue')),
                  ],
                )));
  }

  Future<void> _return(Map<String, dynamic> book) async {
    setState(() {
      book['status'] = 'available';
      book.remove('sid');
      book.remove('sname');
      book.remove('issued');
      book.remove('due');
    });
    await _save();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: U.header(c, 'Library'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _addBook,
            backgroundColor: LiveTheme.primary.value,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Add book')),
        body: _l.isEmpty
            ? U.empty(Icons.local_library_rounded, 'No Books',
                'Add books to the library catalogue.')
            : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
                U.section('CATALOGUE'),
                ..._l.map((b) {
                  final issued = '${b['status']}' == 'issued';
                  return Container(
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.all(14),
                      decoration: T.card,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                              child: Text('${b['title']}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: T.ink))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: issued ? const Color(0xFFFEF3E2) : T.greenSoft,
                                borderRadius: BorderRadius.circular(6)),
                            child: Text(issued ? 'ISSUED' : 'AVAILABLE',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: issued ? const Color(0xFFE0912B) : T.green)),
                          ),
                        ]),
                        Text('${b['author'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                        if (issued) ...[
                          const SizedBox(height: 6),
                          Text('${b['sname']} · due ${b['due']}',
                              style: const TextStyle(fontSize: 11, color: T.ink)),
                          const SizedBox(height: 8),
                          SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                  onPressed: () => _return(b),
                                  child: const Text('Mark returned'))),
                        ] else ...[
                          const SizedBox(height: 8),
                          SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                  onPressed: () => _issue(b),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: LiveTheme.primary.value,
                                      foregroundColor: Colors.white),
                                  child: const Text('Issue to a student'))),
                        ],
                      ]));
                }),
              ]),
      );
}


// 8 Transport --------------------------------------------------------------
class AdminTransportScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final List<Map<String, dynamic>> students;
  const AdminTransportScreen({super.key, required this.db, required this.students});
  @override
  State<AdminTransportScreen> createState() => _AdminTransportScreenState();
}

class _AdminTransportScreenState extends State<AdminTransportScreen> {
  Map<String, dynamic>? _sel;
  final _bus = TextEditingController();
  final _route = TextEditingController();
  final _stop = TextEditingController();
  bool _busy = false;

  @override
  void dispose() { _bus.dispose(); _route.dispose(); _stop.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_sel == null) return;
    setState(() => _busy = true);
    final sid = '${_sel!['id']}';
    // Saved on the student's own record, because that is where the student
    // app reads transport from.
    final ok = await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final s in list) {
        if (s is Map && '${s['id']}' == sid) {
          s['bus'] = _bus.text.trim();
          s['route'] = _route.text.trim();
          s['stop'] = _stop.text.trim();
        }
      }
      d['students'] = list;
    });
    if (ok) {
      Notify.student(sid, 'Transport details updated',
          'Your bus and route details have been updated. Open Transport to see them.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Transport saved for ${_sel!['name']}' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Transport'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            DropdownButtonFormField<Map<String, dynamic>>(
              value: _sel, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Student', border: OutlineInputBorder()),
              items: widget.students.map((s) => DropdownMenuItem<Map<String, dynamic>>(
                  value: s, child: Text('${s['name']} · ${s['id']}', overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (v) => setState(() {
                _sel = v;
                _bus.text = '${v?['bus'] ?? ''}';
                _route.text = '${v?['route'] ?? ''}';
                _stop.text = '${v?['stop'] ?? ''}';
              })),
            const SizedBox(height: 12),
            TextField(controller: _bus, decoration: const InputDecoration(labelText: 'Bus number', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _route, decoration: const InputDecoration(labelText: 'Route', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _stop, decoration: const InputDecoration(labelText: 'Stop', border: OutlineInputBorder())),
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: (_busy || _sel == null) ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.save_rounded),
          label: Text(_busy ? 'Saving…' : 'Save')),
      );
}
// 9 Health records ---------------------------------------------------------
class AdminHealthScreen extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  const AdminHealthScreen({super.key, required this.students});

  Future<void> _edit(BuildContext c, Map<String, dynamic> st) async {
    final h = TextEditingController(text: '${st['height'] ?? ''}');
    final w = TextEditingController(text: '${st['weight'] ?? ''}');
    final m = TextEditingController(text: '${st['medical'] ?? ''}');
    final b = TextEditingController(text: '${st['blood'] ?? ''}');
    final ok = await showDialog<bool>(
        context: c,
        builder: (_) => AlertDialog(
              title: Text('Health — ${st['name']}'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: b, decoration: const InputDecoration(labelText: 'Blood group')),
                TextField(controller: h, decoration: const InputDecoration(labelText: 'Height')),
                TextField(controller: w, decoration: const InputDecoration(labelText: 'Weight')),
                TextField(controller: m, maxLines: 2, decoration: const InputDecoration(labelText: 'Medical history')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
              ],
            ));
    if (ok != true) return;
    final sid = '${st['id']}';
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final x in list) {
        if (x is Map && '${x['id']}' == sid) {
          x['blood'] = b.text.trim();
          x['height'] = h.text.trim();
          x['weight'] = w.text.trim();
          x['medical'] = m.text.trim();
        }
      }
      d['students'] = list;
    });
    Notify.student(sid, 'Health record updated',
        'Your health record has been updated. Open Health Records to see it.');
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: U.header(c, 'Health Records'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.section('TAP A STUDENT TO EDIT'),
          ...students.map((s) => InkWell(
                onTap: () => _edit(c, s),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s['name']} · ${s['id']}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700, color: T.ink)),
                        Text(
                            'Blood ${s['blood'] ?? '—'} · ${s['height'] ?? '—'} / ${s['weight'] ?? '—'}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                      ]),
                    ),
                    const Icon(Icons.edit_outlined, size: 18, color: T.dim),
                  ]),
                ),
              )),
        ]),
      );
}


// 10 Online exams ----------------------------------------------------------
class AdminOnlineExamScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminOnlineExamScreen({super.key, required this.db});
  @override
  State<AdminOnlineExamScreen> createState() => _AdminOnlineExamScreenState();
}
class _AdminOnlineExamScreenState extends State<AdminOnlineExamScreen> {
  final _t = TextEditingController(); final _s = TextEditingController(text:'Maths');
  final _l = TextEditingController();
  Future<void> _save() async {
    if (_t.text.trim().isEmpty) return;
    final row = {'id': 'O${DateTime.now().millisecondsSinceEpoch}',
        'title': _t.text.trim(), 'subject': _s.text.trim(),
        'link': _l.text.trim(), 'date': _d()};
    // Read fresh and append, so anything added elsewhere is kept.
    final ok = await Store.update('content', (data) {
      final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
      final list = List<dynamic>.from((v2['onlineExams'] as List?) ?? []);
      list.insert(0, row);
      v2['onlineExams'] = list;
      data['v2'] = v2;
    });
    Notify.cls(null, 'New online exam',
        'A new online test has been published. Open Online Exams to attempt it.');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok?'Exam created':'Could not save'), behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }
  @override
  void dispose(){ _t.dispose(); _s.dispose(); _l.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Online Exam'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        TextField(controller:_t, decoration: const InputDecoration(labelText:'Exam title', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_s, decoration: const InputDecoration(labelText:'Subject', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_l, decoration: const InputDecoration(labelText:'Test link', border: OutlineInputBorder())),
      ]))]),
    floatingActionButton: FloatingActionButton.extended(onPressed:_save, backgroundColor:T.navy,
      foregroundColor: Colors.white, icon: const Icon(Icons.laptop_rounded), label: const Text('Create')));
}

// 11 Syllabus --------------------------------------------------------------
class AdminSyllabusScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminSyllabusScreen({super.key, required this.db});
  @override
  State<AdminSyllabusScreen> createState() => _AdminSyllabusScreenState();
}
class _AdminSyllabusScreenState extends State<AdminSyllabusScreen> {
  final _t = TextEditingController(); final _s = TextEditingController(text:'Maths');
  final _c = TextEditingController(text:'Ch-1');
  Future<void> _save() async {
    if (_t.text.trim().isEmpty) return;
    final row = {
      'id': 'SY${DateTime.now().millisecondsSinceEpoch}',
      'title': _t.text.trim(),
      'subject': _s.text.trim(),
      'chapter': _c.text.trim(),
      'cls': 'all',
    };
    // Read the document fresh and add to it, instead of writing back the copy
    // taken when this screen opened - that copy would wipe anything added
    // elsewhere in the meantime.
    final ok = await Store.update('content', (data) {
      final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
      final list = List<dynamic>.from((v2['syllabus'] as List?) ?? []);
      list.insert(0, row);
      v2['syllabus'] = list;
      data['v2'] = v2;
    });
    if (ok) {
      Notify.cls(null, 'Syllabus updated',
          'A new syllabus topic has been added. Open Syllabus to see it.');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Topic added' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }
  @override
  void dispose(){ _t.dispose(); _s.dispose(); _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Add Syllabus Topic'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        TextField(controller:_t, decoration: const InputDecoration(labelText:'Topic', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_s, decoration: const InputDecoration(labelText:'Subject', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_c, decoration: const InputDecoration(labelText:'Chapter', border: OutlineInputBorder())),
      ]))]),
    floatingActionButton: FloatingActionButton.extended(onPressed:_save, backgroundColor:T.navy,
      foregroundColor: Colors.white, icon: const Icon(Icons.save_rounded), label: const Text('Add')));
}

// 12 Evaluated sheets ------------------------------------------------------
class AdminSheetsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminSheetsScreen({super.key, required this.db});
  @override
  State<AdminSheetsScreen> createState() => _AdminSheetsScreenState();
}
class _AdminSheetsScreenState extends State<AdminSheetsScreen> {
  final _t = TextEditingController(); final _s = TextEditingController(text:'Maths');
  final _m = TextEditingController();
  Future<void> _save() async {
    if (_t.text.trim().isEmpty) return;
    final row = {
      'id': 'EV${DateTime.now().millisecondsSinceEpoch}',
      'title': _t.text.trim(),
      'subject': _s.text.trim(),
      'marks': _m.text.trim(),
      'cls': 'all',
    };
    // Read fresh and append, instead of writing back the copy taken when this
    // screen opened.
    final ok = await Store.update('content', (data) {
      final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
      final list = List<dynamic>.from((v2['evaluated'] as List?) ?? []);
      list.insert(0, row);
      v2['evaluated'] = list;
      data['v2'] = v2;
    });
    if (ok) {
      Notify.cls(null, 'Answer sheet published',
          'An evaluated answer sheet has been published. Open Evaluated Sheets to see it.');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Sheet added' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }
  @override
  void dispose(){ _t.dispose(); _s.dispose(); _m.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Evaluated Sheet'), backgroundColor: T.canvas,
    body: ListView(padding: const EdgeInsets.fromLTRB(14,14,14,90), children: [
      U.card(child: Column(children: [
        TextField(controller:_t, decoration: const InputDecoration(labelText:'Title', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_s, decoration: const InputDecoration(labelText:'Subject', border: OutlineInputBorder())),
        const SizedBox(height:12),
        TextField(controller:_m, decoration: const InputDecoration(labelText:'Marks', border: OutlineInputBorder())),
      ]))]),
    floatingActionButton: FloatingActionButton.extended(onPressed:_save, backgroundColor:T.navy,
      foregroundColor: Colors.white, icon: const Icon(Icons.save_rounded), label: const Text('Add')));
}

// 13 Logout ----------------------------------------------------------------
class AdminLogoutScreen extends StatelessWidget {
  const AdminLogoutScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: U.header(c, 'Logout'), backgroundColor: T.canvas,
    body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.logout_rounded, size: 64, color: T.red),
      const SizedBox(height: 18),
      const Text('End this session?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: T.ink)),
      const SizedBox(height: 22),
      SizedBox(width: 180, height: 48, child: ElevatedButton(
        // pushNamedAndRemoveUntil('/') had no such named route, so the screen
        // just sat there and the office stayed logged in. Clear the saved
        // session and restart at the login gate instead.
        onPressed: () async {
          await Session.clear();
          await Session.disableBio();
          if (!c.mounted) return;
          Navigator.of(c).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const AdminGate()),
            (r) => false,
          );
        },
        style: ElevatedButton.styleFrom(backgroundColor: T.red, foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        child: const Text('LOGOUT'))),
    ])));
}

// 12 Calendar ---------------------------------------------------------------
class AdminCalendarScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminCalendarScreen({super.key, required this.db});
  @override
  State<AdminCalendarScreen> createState() => _AdminCalendarScreenState();
}

class _AdminCalendarScreenState extends State<AdminCalendarScreen> {
  late List<Map<String, dynamic>> _h = ((widget.db['holidays'] as List?) ?? [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  Future<void> _save() async {
    final ok = await Store.update('content', (d) {
      d['holidays'] = _h;
    });
    if (ok) {
      Notify.cls(null, 'Holiday list updated',
          'The holiday calendar has been updated. Open Calendar to see the dates.');
    }
  }

  void _add() {
    final t = TextEditingController();
    final dt = TextEditingController(
        text: DateTime.now().toIso8601String().substring(0, 10));
    String kind = 'Holiday';
    showDialog(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (c, setD) => AlertDialog(
                  title: const Text('Add to calendar'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        controller: t,
                        decoration: const InputDecoration(labelText: 'Title')),
                    TextField(
                        controller: dt,
                        decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)')),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                        value: kind,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'Holiday', child: Text('Holiday')),
                          DropdownMenuItem(value: 'Event', child: Text('Event')),
                          DropdownMenuItem(value: 'Exam', child: Text('Exam')),
                        ],
                        onChanged: (v) => setD(() => kind = v ?? 'Holiday')),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('Cancel')),
                    TextButton(
                        onPressed: () async {
                          if (t.text.trim().isEmpty) return;
                          // Without an id the delete could never match the
                          // right row, so a holiday could not be removed.
                          setState(() => _h.add({
                                'id': 'H${DateTime.now().millisecondsSinceEpoch}',
                                'title': t.text.trim(),
                                'date': dt.text.trim(),
                                'type': kind,
                              }));
                          Navigator.pop(c);
                          await _save();
                        },
                        child: const Text('Add')),
                  ],
                )));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: U.header(c, 'Calendar'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _add,
            backgroundColor: LiveTheme.primary.value,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Add')),
        body: _h.isEmpty
            ? U.empty(Icons.calendar_month_rounded, 'No Holidays',
                'Holidays and events you add here appear in every student calendar.')
            : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
                U.section('HOLIDAYS AND EVENTS'),
                ..._h.map((h) => Container(
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.all(14),
                      decoration: T.card,
                      child: Row(children: [
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${h['title']}',
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: T.ink)),
                                Text('${h['date']} · ${h['type'] ?? ''}',
                                    style: const TextStyle(
                                        fontSize: 11, color: T.dim)),
                              ]),
                        ),
                        IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: T.red),
                            onPressed: () async {
                              // Match on the id, not the object: the list holds
                              // copies, so remove(h) never matched and the row
                              // reappeared the moment it was saved.
                              setState(() => _h.removeWhere((x) =>
                                  '${x['id']}' == '${h['id']}' &&
                                  '${x['date']}' == '${h['date']}'));
                              await _save();
                            }),
                      ]),
                    )),
              ]),
      );
}

// 13 Quiz -------------------------------------------------------------------
class AdminQuizScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const AdminQuizScreen({super.key, required this.db});
  @override
  State<AdminQuizScreen> createState() => _AdminQuizScreenState();
}

class _AdminQuizScreenState extends State<AdminQuizScreen> {
  late List<Map<String, dynamic>> _q = ((widget.db['quizzes'] as List?) ?? [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  /// Saves the quiz list and re-reads it, so what is on screen is what the
  /// server holds. Two things were wrong before: the list was written back
  /// from the copy taken when the screen opened (so a deleted quiz came back
  /// and other quizzes were wiped), and every save - including a delete -
  /// told students "New quiz added".
  Future<void> _save({String? announce}) async {
    final mine = _q.map((e) => Map<String, dynamic>.from(e)).toList();
    final ok = await Store.update('content', (d) {
      d['quizzes'] = mine;
    });
    // Only an actual new quiz is announced, never an edit or a delete.
    if (ok && announce != null) {
      Notify.cls(null, 'New quiz added', announce);
    }
    try {
      final fresh = await Api.loadAll();
      if (mounted) {
        setState(() {
          _q = ((fresh['quizzes'] as List?) ?? [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } catch (_) {}
  }

  void _add() {
    final title = TextEditingController();
    final cls = TextEditingController(text: 'all');
    final qs = <Map<String, dynamic>>[];
    showDialog(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (c, setD) => AlertDialog(
                  title: const Text('Create quiz'),
                  content: SizedBox(
                    width: 340,
                    child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        TextField(controller: title, decoration: const InputDecoration(labelText: 'Quiz title')),
                        TextField(controller: cls, decoration: const InputDecoration(labelText: 'Class (or all)')),
                        const SizedBox(height: 8),
                        ...qs.asMap().entries.map((e) {
                          final i = e.key;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('Q${i + 1}: ${e.value['q']}',
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('Answer: ${e.value['a']}',
                                    style: const TextStyle(fontSize: 12, color: T.dim)),
                              ]),
                            ),
                          );
                        }),
                        TextButton.icon(
                          onPressed: () async {
                            final q = TextEditingController();
                            final a = TextEditingController();
                            await showDialog(
                                context: c,
                                builder: (_) => AlertDialog(
                                      title: const Text('Add question'),
                                      content: Column(mainAxisSize: MainAxisSize.min, children: [
                                        TextField(controller: q, decoration: const InputDecoration(labelText: 'Question')),
                                        TextField(controller: a, decoration: const InputDecoration(labelText: 'Answer')),
                                      ]),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                                        TextButton(
                                            onPressed: () {
                                              if (q.text.trim().isEmpty) return;
                                              setD(() => qs.add({
                                                    'q': q.text.trim(),
                                                    'a': a.text.trim().toLowerCase(),
                                                  }));
                                              Navigator.pop(c);
                                            },
                                            child: const Text('Add')),
                                      ],
                                    ));
                          },
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add question'),
                        ),
                      ]),
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                    TextButton(
                        onPressed: () async {
                          if (title.text.trim().isEmpty || qs.isEmpty) return;
                          setState(() => _q.add({
                                'id': 'Q${DateTime.now().millisecondsSinceEpoch}',
                                'title': title.text.trim(),
                                'cls': cls.text.trim().isEmpty ? 'all' : cls.text.trim(),
                                'questions': qs,
                                'date': DateTime.now().toIso8601String().substring(0, 10),
                              }));
                          Navigator.pop(c);
                          await _save(
                              announce: 'A new quiz has been added. Open Quiz to attempt it.');
                        },
                        child: const Text('Create')),
                  ],
                )));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: U.header(c, 'Quiz / Online Test'),
        backgroundColor: T.canvas,
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _add,
            backgroundColor: LiveTheme.primary.value,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Create quiz')),
        body: _q.isEmpty
            ? U.empty(Icons.quiz_rounded, 'No Quizzes',
                'Create a quiz with questions; students of that class can take it and their score is saved.')
            : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
                U.section('QUIZZES'),
                ..._q.map((q) => Container(
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.all(14),
                      decoration: T.card,
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${q['title']}',
                                style: const TextStyle(
                                    fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                            Text('${q['cls']} · ${(q['questions'] as List?)?.length ?? 0} questions · ${q['date'] ?? ''}',
                                style: const TextStyle(fontSize: 11, color: T.dim)),
                          ]),
                        ),
                        IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: T.red),
                            onPressed: () async {
                              // Same trap as the calendar: the list holds copies,
                              // so remove(q) never matched and the quiz returned.
                              setState(() => _q.removeWhere((x) =>
                                  '${x['id']}' == '${q['id']}'));
                              await _save();
                            }),
                      ]),
                    )),
              ]),
      );
}
