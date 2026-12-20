import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'opener.dart';
import 'store.dart';
import 'ui.dart';
import 'services.dart';
import 'notify.dart';
import 'upload.dart';

/// Batch of seven more admin actions. All write to Firebase.

String _today() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

// 1 ---------------------------------------------------------------- Gallery
class GalleryUploadScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const GalleryUploadScreen({super.key, required this.db});
  @override
  State<GalleryUploadScreen> createState() => _GalleryUploadScreenState();
}

class _GalleryUploadScreenState extends State<GalleryUploadScreen> {
  final _title = TextEditingController();
  final _link = TextEditingController();
  String? _url;
  // photo | video | link — the gallery takes all three, not just pictures.
  String _kind = 'photo';
  bool _busy = false;

  @override
  void dispose() { _title.dispose(); _link.dispose(); super.dispose(); }

  Future<void> _pick() async {
    setState(() => _busy = true);
    final u = _kind == 'video' ? await Upload.video() : await Upload.photo();
    if (!mounted) return;
    setState(() { _busy = false; if (u != null) _url = u; });
  }

  Future<void> _save() async {
    final link = _link.text.trim();
    if (_kind == 'link') {
      if (link.isEmpty) return;
    } else if (_url == null) {
      return;
    }
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final g = List<dynamic>.from((data['gallery'] as List?) ?? []);
    g.insert(0, {
      'id': 'G${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim().isEmpty ? 'Album' : _title.text.trim(),
      'img': _kind == 'link' ? link : _url,
      'type': _kind,
      'date': _today(),
    });
    data['gallery'] = g;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Notify.cls('all', 'New photo album',
          _title.text.trim().isEmpty ? 'A new album was added' : _title.text.trim());
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Added to gallery' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Gallery Upload'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title,
                decoration: const InputDecoration(labelText: 'Album title', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'photo', label: Text('Photo'), icon: Icon(Icons.image_rounded, size: 16)),
                ButtonSegment(value: 'video', label: Text('Video'), icon: Icon(Icons.videocam_rounded, size: 16)),
                ButtonSegment(value: 'link', label: Text('Link'), icon: Icon(Icons.link_rounded, size: 16)),
              ],
              selected: {_kind},
              onSelectionChanged: (v) => setState(() {
                _kind = v.first;
                _url = null;
                _link.clear();
              }),
            ),
            const SizedBox(height: 14),
            if (_kind == 'link')
              TextField(controller: _link,
                  decoration: const InputDecoration(
                      labelText: 'Paste a link (YouTube, Drive, website)',
                      border: OutlineInputBorder()))
            else ...[
              if (_url != null)
                _kind == 'video'
                    ? Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8EEF6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                            child: Icon(Icons.play_circle_fill_rounded,
                                size: 54, color: T.navy)))
                    : ClipRRect(borderRadius: BorderRadius.circular(12),
                        child: Image.network(_url!, height: 180, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox(height: 180))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, height: 46,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: Icon(_kind == 'video'
                      ? Icons.videocam_rounded
                      : Icons.photo_camera_rounded, size: 18),
                  label: Text(_url == null
                      ? (_kind == 'video' ? 'CHOOSE VIDEO' : 'CHOOSE PHOTO')
                      : 'CHOOSE ANOTHER'),
                  style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                      side: const BorderSide(color: Color(0xFFC7D2E0), width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
            ],
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.cloud_upload_rounded),
          label: Text(_busy ? 'Working…' : 'Upload')),
      );
}

// 2 --------------------------------------------------------- Study material
class StudyUploadScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const StudyUploadScreen({super.key, required this.db});
  @override
  State<StudyUploadScreen> createState() => _StudyUploadScreenState();
}

class _StudyUploadScreenState extends State<StudyUploadScreen> {
  final _title = TextEditingController();
  final _subj = TextEditingController(text: 'Maths');
  String? _url;
  bool _busy = false;

  @override
  void dispose() { _title.dispose(); _subj.dispose(); super.dispose(); }

  // Several files can go up together now; the first one is kept as the
  // record's main file and the rest ride along in 'files'.
  final List<String> _extra = [];

  Future<void> _pick() async {
    setState(() => _busy = true);
    final ups = await Upload.anyFiles();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ups.isNotEmpty) {
        _url ??= ups.first;
        for (final u in ups) {
          if (u != _url && !_extra.contains(u)) _extra.add(u);
        }
      }
    });
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final n = List<dynamic>.from((data['notes'] as List?) ?? []);
    n.insert(0, {
      'id': 'M${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'subject': _subj.text.trim(),
      'cls': 'all',
      'date': _today(),
      if (_url != null) 'file': _url,
      if (_extra.isNotEmpty) 'files': [if (_url != null) _url, ..._extra],
    });
    data['notes'] = n;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Notify.cls('all', 'New study material',
          _title.text.trim().isEmpty ? 'New material uploaded' : _title.text.trim());
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Material uploaded' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Study Material'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title,
                decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _subj,
                decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, height: 46,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.attach_file_rounded, size: 18),
                label: Text(_url == null ? 'CHOOSE FILE' : 'FILE ATTACHED'),
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
          ])),
          // Everything already uploaded, with a delete on each one.
          if (((widget.db['notes'] as List?) ?? []).isNotEmpty) ...[
            U.section('UPLOADED MATERIAL'),
            ...(((widget.db['notes'] as List?) ?? []).whereType<Map>()).map((n) {
              final m = Map<String, dynamic>.from(n);
              final hasFile = '${m['file'] ?? ''}'.isNotEmpty;
              return Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(14),
                decoration: T.card,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['title'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700, color: T.ink)),
                      Text('${m['subject'] ?? ''} · ${m['date'] ?? ''}${hasFile ? ' · file attached' : ''}',
                          style: const TextStyle(fontSize: 11, color: T.dim)),
                    ]),
                  ),
                  if (hasFile)
                    IconButton(
                      icon: const Icon(Icons.open_in_new, size: 18, color: T.dim),
                      onPressed: () => Opener.open('${m['file']}'),
                    ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: T.red),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                                title: const Text('Delete this material?'),
                                content: Text('${m['title']} will be removed for every student.'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text('Cancel')),
                                  TextButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: const Text('Delete',
                                          style: TextStyle(color: T.red))),
                                ],
                              ));
                      if (ok != true) return;
                      final list = List<dynamic>.from((widget.db['notes'] as List?) ?? [])
                        ..removeWhere((x) => x is Map && '${x['id']}' == '${m['id']}');
                      await Store.update('content', (d) => d['notes'] = list);
                      if (!context.mounted) return;
                      Navigator.pop(context, true);
                    },
                  ),
                ]),
              );
            }),
          ],
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.cloud_upload_rounded),
          label: Text(_busy ? 'Working…' : 'Upload')),
      );
}

// 3 ------------------------------------------------------------- Classwork
class ClassworkAddScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const ClassworkAddScreen({super.key, required this.db});
  @override
  State<ClassworkAddScreen> createState() => _ClassworkAddScreenState();
}

class _ClassworkAddScreenState extends State<ClassworkAddScreen> {
  final _title = TextEditingController();
  final _subj = TextEditingController(text: 'Maths');
  final _body = TextEditingController();
  bool _busy = false;
  String _cls = 'all';

  @override
  void dispose() { _title.dispose(); _subj.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final c = List<dynamic>.from((v2['classwork'] as List?) ?? []);
    c.insert(0, {
      'id': 'C${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'subject': _subj.text.trim(),
      'body': _body.text.trim(),
      'cls': _cls,
      'date': _today(),
    });
    v2['classwork'] = c;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Notify.cls(_cls == 'all' ? null : _cls, 'New classwork', _title.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Classwork added' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Add Classwork'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _subj, decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _body, maxLines: 4,
                decoration: const InputDecoration(labelText: 'Details', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _cls,
              decoration: const InputDecoration(
                  labelText: 'Send notification to', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Everyone')),
                ...(((widget.db['classes'] as List?) ?? [])
                    .map((e) => '$e')
                    .where((e) => e.isNotEmpty)
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))),
              ],
              onChanged: (v) => setState(() => _cls = v ?? 'all')),

            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _cls,
              decoration: const InputDecoration(
                  labelText: 'Send notification to', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Everyone')),
                ...(((widget.db['classes'] as List?) ?? [])
                    .map((e) => '$e')
                    .where((e) => e.isNotEmpty)
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))),
              ],
              onChanged: (v) => setState(() => _cls = v ?? 'all')),
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.save_rounded),
          label: Text(_busy ? 'Saving…' : 'Save')),
      );
}

// 4 ---------------------------------------------------------------- Events
class EventAddScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const EventAddScreen({super.key, required this.db});
  @override
  State<EventAddScreen> createState() => _EventAddScreenState();
}

class _EventAddScreenState extends State<EventAddScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _date = TextEditingController(text: _today());
  bool _busy = false;
  String _cls = 'all';

  @override
  void dispose() { _title.dispose(); _body.dispose(); _date.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final e = List<dynamic>.from((v2['events'] as List?) ?? []);
    e.insert(0, {
      'id': 'E${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'date': _date.text.trim(),
    });
    v2['events'] = e;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Notify.cls(_cls == 'all' ? null : _cls, 'New event', _title.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Event created' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Create Event'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Event name', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _date, decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _body, maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _cls,
              decoration: const InputDecoration(
                  labelText: 'Send notification to', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Everyone')),
                ...(((widget.db['classes'] as List?) ?? [])
                    .map((e) => '$e')
                    .where((e) => e.isNotEmpty)
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))),
              ],
              onChanged: (v) => setState(() => _cls = v ?? 'all')),

          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.event_rounded),
          label: Text(_busy ? 'Saving…' : 'Create')),
      );
}

// 5 --------------------------------------------------------------- Surveys
class SurveyAddScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const SurveyAddScreen({super.key, required this.db});
  @override
  State<SurveyAddScreen> createState() => _SurveyAddScreenState();
}

class _SurveyAddScreenState extends State<SurveyAddScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;
  String _cls = 'all';

  @override
  void dispose() { _title.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final s = List<dynamic>.from((v2['surveys'] as List?) ?? []);
    s.insert(0, {
      'id': 'S${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'date': _today(),
    });
    v2['surveys'] = s;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Notify.cls(_cls == 'all' ? null : _cls, 'New survey', _title.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Survey created' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Create Survey'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Survey title', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _body, maxLines: 4,
                decoration: const InputDecoration(labelText: 'Questions or note', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _cls,
              decoration: const InputDecoration(
                  labelText: 'Send notification to', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Everyone')),
                ...(((widget.db['classes'] as List?) ?? [])
                    .map((e) => '$e')
                    .where((e) => e.isNotEmpty)
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))),
              ],
              onChanged: (v) => setState(() => _cls = v ?? 'all')),

          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.checklist_rounded),
          label: Text(_busy ? 'Saving…' : 'Create')),
      );
}

// 6 ------------------------------------------------------------------- PTM
class PtmAddScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const PtmAddScreen({super.key, required this.db});
  @override
  State<PtmAddScreen> createState() => _PtmAddScreenState();
}

class _PtmAddScreenState extends State<PtmAddScreen> {
  final _title = TextEditingController(text: 'Parent-Teacher Meeting');
  final _date = TextEditingController(text: _today());
  final _time = TextEditingController(text: '10:00 AM');
  final _note = TextEditingController();
  bool _busy = false;
  String _cls = 'all';

  @override
  void dispose() { _title.dispose(); _date.dispose(); _time.dispose(); _note.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() => _busy = true);
    final data = Map<String, dynamic>.from(await Api.loadAll());
    final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
    final p = List<dynamic>.from((v2['ptm'] as List?) ?? []);
    p.insert(0, {
      'id': 'P${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim(),
      'date': _date.text.trim(),
      'time': _time.text.trim(),
      'note': _note.text.trim(),
    });
    v2['ptm'] = p;
    data['v2'] = v2;
    final ok = await Services.save('content', data);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Notify.cls(_cls == 'all' ? null : _cls, 'PTM scheduled', _title.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'PTM scheduled' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, 'Schedule PTM'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _date, decoration: const InputDecoration(labelText: 'Date', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _time, decoration: const InputDecoration(labelText: 'Time', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _note, maxLines: 3,
                decoration: const InputDecoration(labelText: 'Note', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _cls,
              decoration: const InputDecoration(
                  labelText: 'Send notification to', border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Everyone')),
                ...(((widget.db['classes'] as List?) ?? [])
                    .map((e) => '$e')
                    .where((e) => e.isNotEmpty)
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))),
              ],
              onChanged: (v) => setState(() => _cls = v ?? 'all')),

          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.groups_rounded),
          label: Text(_busy ? 'Saving…' : 'Schedule')),
      );
}

// 7 ------------------------------------------------------- Full student form
class StudentFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final Map<String, dynamic> db;
  final List<Map<String, dynamic>> students;
  const StudentFormScreen(
      {super.key, this.existing, required this.db, required this.students});
  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: '${widget.existing?['name'] ?? ''}'),
    'cls': TextEditingController(text: '${widget.existing?['cls'] ?? ''}'),
    'roll': TextEditingController(text: '${widget.existing?['roll'] ?? ''}'),
    'pin': TextEditingController(text: '${widget.existing?['pin'] ?? ''}'),
    'mfee': TextEditingController(text: '${widget.existing?['mfee'] ?? '1200'}'),
    'father': TextEditingController(text: '${widget.existing?['father'] ?? ''}'),
    'mother': TextEditingController(text: '${widget.existing?['mother'] ?? ''}'),
    'phone': TextEditingController(text: '${widget.existing?['phone'] ?? ''}'),
    'dob': TextEditingController(text: '${widget.existing?['dob'] ?? ''}'),
    'address': TextEditingController(text: '${widget.existing?['address'] ?? ''}'),
    'blood': TextEditingController(text: '${widget.existing?['blood'] ?? ''}'),
    // These showed as N/A on the profile with no way to fill them.
    'admissionNo': TextEditingController(text: '${widget.existing?['admissionNo'] ?? ''}'),
    'gender': TextEditingController(text: '${widget.existing?['gender'] ?? ''}'),
    'nationality': TextEditingController(text: '${widget.existing?['nationality'] ?? ''}'),
    'category': TextEditingController(text: '${widget.existing?['category'] ?? ''}'),
    'motherTongue': TextEditingController(text: '${widget.existing?['motherTongue'] ?? ''}'),
    'email': TextEditingController(text: '${widget.existing?['email'] ?? ''}'),
  };
  bool _busy = false;
  String? _photo;

  @override
  void initState() {
    super.initState();
    _photo = '${widget.existing?['photo'] ?? ''}'.isEmpty
        ? null
        : '${widget.existing!['photo']}';
  }

  Future<void> _pickPhoto() async {
    setState(() => _busy = true);
    final u = await Upload.photo();
    if (!mounted) return;
    setState(() { _busy = false; if (u != null) _photo = u; });
  }

  @override
  void dispose() { for (final c in _c.values) { c.dispose(); } super.dispose(); }

  Future<void> _save() async {
    if (_c['name']!.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final list = widget.students.map((s) => Map<String, dynamic>.from(s)).toList();
    final rec = <String, dynamic>{
      'name': _c['name']!.text.trim(),
      'cls': _c['cls']!.text.trim(),
      'roll': _c['roll']!.text.trim(),
      'pin': _c['pin']!.text.trim().isEmpty ? '1234' : _c['pin']!.text.trim(),
      'mfee': num.tryParse(_c['mfee']!.text) ?? 1200,
      'father': _c['father']!.text.trim(),
      'mother': _c['mother']!.text.trim(),
      'phone': _c['phone']!.text.trim(),
      'dob': _c['dob']!.text.trim(),
      'address': _c['address']!.text.trim(),
      'blood': _c['blood']!.text.trim(),
      'admissionNo': _c['admissionNo']!.text.trim(),
      'gender': _c['gender']!.text.trim(),
      'nationality': _c['nationality']!.text.trim(),
      'category': _c['category']!.text.trim(),
      'motherTongue': _c['motherTongue']!.text.trim(),
      'email': _c['email']!.text.trim(),
      if (_photo != null && _photo!.isNotEmpty) 'photo': _photo,
    };
    if (widget.existing == null) {
      // never reuse an id: take the highest SNI number in use and add one
      var maxN = 0;
      for (final s in list) {
        final id = '${s['id'] ?? ''}';
        final m = RegExp(r'SNI-(\d+)').firstMatch(id);
        if (m != null) {
          final v = int.tryParse(m.group(1)!) ?? 0;
          if (v > maxN) maxN = v;
        }
      }
      rec['id'] = 'SNI-${(maxN + 1).toString().padLeft(3, '0')}';
      rec['paidTotal'] = 0;
      rec['payments'] = [];
      list.add(rec);
    } else {
      final id = '${widget.existing!['id']}';
      for (var i = 0; i < list.length; i++) {
        if ('${list[i]['id']}' == id) {
          list[i] = {...list[i], ...rec};
        }
      }
    }
    final ok = await Services.save('students', {'students': list});
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Student saved' : 'Could not save'),
        behavior: SnackBarBehavior.floating));
    if (ok) Navigator.pop(context, true);
  }

  /// Every class the institute has, so the office picks instead of typing.
  List<String> get _clsList {
    final raw = ((widget.db['classes'] as List?) ?? [])
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final cur = _c['cls']!.text.trim();
    if (cur.isNotEmpty && !raw.contains(cur)) raw.insert(0, cur);
    return raw;
  }

  Widget _f(String k, String label, {int lines = 1, bool num = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _c[k],
          maxLines: lines,
          keyboardType: num ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, widget.existing == null ? 'New Student' : 'Edit Student'),
        backgroundColor: T.canvas,
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          U.card(child: Column(children: [
            GestureDetector(
              onTap: _busy ? null : _pickPhoto,
              child: CircleAvatar(
                radius: 44,
                backgroundColor: const Color(0xFFEAF0F7),
                backgroundImage:
                    (_photo != null && _photo!.isNotEmpty)
                        ? NetworkImage(_photo!)
                        : null,
                child: (_photo == null || _photo!.isEmpty)
                    ? const Icon(Icons.add_a_photo_rounded,
                        size: 28, color: T.navy)
                    : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(_photo == null ? 'Add photo' : 'Change photo',
                style: const TextStyle(fontSize: 11.5, color: T.dim)),
            const SizedBox(height: 14),
            _f('name', 'Full name'),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                value: _clsList.contains(_c['cls']!.text.trim())
                    ? _c['cls']!.text.trim()
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Class / Batch',
                    border: OutlineInputBorder(),
                    isDense: true),
                items: _clsList
                    .map((e) => DropdownMenuItem(
                        value: e,
                        child: Text(e, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setState(() => _c['cls']!.text = v ?? ''),
              ),
            ),
            _f('roll', 'Roll number'),
            _f('pin', 'PIN (blank = 1234)'),
            _f('mfee', 'Monthly fee', num: true),
          ])),
          U.card(child: Column(children: [
            _f('father', "Father's name"),
            _f('mother', "Mother's name"),
            _f('phone', 'Phone'),
            _f('dob', 'Date of birth'),
            _f('blood', 'Blood group'),
            _f('admissionNo', 'Admission number'),
            _f('gender', 'Gender'),
            _f('nationality', 'Nationality'),
            _f('category', 'Category'),
            _f('motherTongue', 'Mother tongue'),
            _f('email', 'Student email'),
            _f('address', 'Address', lines: 3),
          ])),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _save,
          backgroundColor: T.navy, foregroundColor: Colors.white,
          icon: const Icon(Icons.save_rounded),
          label: Text(_busy ? 'Saving…' : 'Save student')),
      );
}
