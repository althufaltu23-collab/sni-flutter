import 'package:flutter/material.dart';
import 'theme.dart';
import 'session.dart';
import 'payment_qr.dart';
import 'store.dart';
import 'student_notifications.dart';
import 'sent_items.dart';
import 'suggestions.dart';
import 'admin_receipts.dart';
import 'api.dart';
import 'today_summary.dart';
import 'hw_subs.dart';
import 'fees_due.dart';
import 'fee_calc.dart';
import 'ui.dart';
import 'services.dart';
import 'admin_actions.dart';
import 'admin_actions2.dart';
import 'admin_actions3.dart';
import 'admin_actions4.dart';
import 'admin_actions5.dart';
import 'admin_actions6.dart';

class AdminScreen extends StatefulWidget {
  final Map<String, dynamic> teacher;
  final Map<String, dynamic> db;
  const AdminScreen({super.key, required this.teacher, required this.db});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {

  static const _features = <List<String>>[
    ['Students', 'person', 'Add, edit, remove students'],
    ['Attendance', 'check', 'Mark daily attendance'],
    ['Fees', 'money', 'Collect fees, fee heads'],
    ['Fees Due', 'due', 'Who owes money, send WhatsApp or SMS'],
    ['Homework Inbox', 'inbox', 'Homework the students sent back'],
    ['Sent Items', 'sent', 'What you published - remove a mistake'],
    ['Receipts', 'receipt', 'Print and share receipts'],
    ['Homework', 'hw', 'Publish homework'],
    ['Classwork', 'book', 'Publish classwork'],
    ['Exams', 'chart', 'Create exams and enter marks'],
    ['Timetable', 'table', 'Edit class timetable'],
    ['Notice Board', 'bell', 'Publish notices'],
    ['Gallery', 'photo', 'Upload photos and albums'],
    ['Calendar', 'cal', 'Holidays and events'],
    ['Quiz', 'quiz', 'Create online tests with questions'],
    ['Study Center', 'notes', 'Upload notes and PDFs'],
    ['Syllabus', 'list', 'Publish syllabus'],
    ['Live Classes', 'video', 'Start a live class'],
    ['Messages', 'chat', 'Send SMS and WhatsApp'],
    ['CCTV', 'camera', 'Camera links'],
    ['Health Records', 'health', 'Medical notes per student'],
    ['Suggestion Box', 'suggest', 'Notes and complaints from parents'],
    ['Library', 'library', 'Issue and return books'],
    ['Online Exams', 'exam', 'Set exams students can take'],
    ['Transport', 'bus', 'Bus, route and stop per student'],
    ['Today Summary', 'summary', 'What happened in the institute today'],
    ['Doubts', 'help', 'Answer student doubts'],
    ['Evaluated Sheets', 'sheet', 'Upload answer sheets'],
    ['PTM', 'meet', 'Schedule parent meetings'],
    ['Surveys', 'survey', 'Create surveys'],
    ['Events', 'event', 'Create institute events'],
    ['Staff', 'group', 'Add, edit, remove teachers'],
    ['Admins', 'shield', 'Manage admins'],
    ['Classes', 'class', 'Manage classes and batches'],
    ['Fee Heads', 'tag', 'Create fee heads'],
    ['Discounts', 'off', 'Apply discounts'],
    ['Late Fine', 'clock', 'Late fine rules'],
    ['Payments', 'upi', 'Verify UPI payments'],
    ['Reports', 'report', 'Monthly reports'],
    ['ID Cards', 'id', 'Print ID cards'],
    ['Promote', 'up', 'Promote to next class'],
    ['Backup', 'cloud', 'Backup and restore'],
    ['Notifications', 'notif', 'Send push to a class'],
    ['Location', 'pin', 'Student locations'],
    ['Settings', 'gear', 'App settings'],
    ['Theme', 'theme', 'Change theme'],
    ['Language', 'lang', 'Change language'],
    ['Payment QR', 'qr', 'Your own UPI id and QR'],
    ['Biometric', 'finger', 'Enable or disable fingerprint login'],
    ['Security', 'lock', 'Change password'],
    ['Logout', 'out', 'End the session'],
  ];

  String _tab = 'home';
  String _clsFilter = 'All';

  List<String> get _classes {
    final set = <String>{};
    for (final s in _students) {
      final c = '${s['cls'] ?? ''}'.trim();
      if (c.isNotEmpty) set.add(c);
    }
    final list = set.toList()..sort();
    return ['All', ...list];
  }

  /// The Students tab lists everyone. The Fees tab lists only the people who
  /// actually owe money, newest largest first - before this both tabs rendered
  /// the identical list, so they looked like the same screen.
  List<Map<String, dynamic>> get _shown {
    var list = _students;
    if (_tab == 'fees') {
      list = list.where((s) => FeeCalc.due(s) > 0).toList()
        ..sort((a, b) => FeeCalc.due(b).compareTo(FeeCalc.due(a)));
    }
    if (_clsFilter != 'All') {
      list = list.where((s) => '${s['cls'] ?? ''}' == _clsFilter).toList();
    }
    return list;
  }
  late Map<String, dynamic> _db = widget.db;
  /// The main admin sees the whole institute. Every other teacher sees only
  /// the students that belong to them, so one teacher never sees another's
  /// children, their fees or their counts.
  bool get _isMainAdmin => '${widget.teacher['id'] ?? ''}' == 'ADM-1';

  List<Map<String, dynamic>> _visibleStudents(Map<String, dynamic> db) {
    final all = ((db['students'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        // The demo record is kept for Play Store review but hidden from lists,
        // counts and reports.
        .where((e) => '${e['id']}' != 'SNI-DEMO');
    if (_isMainAdmin) return all.toList();
    final me = '${widget.teacher['id'] ?? ''}';
    return all
        .where((e) => '${e['owner'] ?? ''}'.isEmpty || '${e['owner']}' == me)
        .toList();
  }

  late List<Map<String, dynamic>> _students = _visibleStudents(widget.db);

  double _dueOf(Map<String, dynamic> s) => FeeCalc.due(s);

  double get _totDue => _students.fold(0.0, (a, s) => a + _dueOf(s));

  /// Saves the student records this admin can see, and leaves every other
  /// record exactly as it was.
  ///
  /// This used to write `_students` straight back, but `_students` is the
  /// FILTERED list. For a second teacher that meant the other 45 children were
  /// deleted from the document on any save. The merge below keeps them.
  Future<void> _saveAll() async {
    if (_isMainAdmin) {
      await Services.save('students', {'students': _students});
      return;
    }
    final ok = await Store.update('students', (d) {
      final all = List<dynamic>.from((d['students'] as List?) ?? []);
      final mine = {for (final s in _students) '${s['id']}': s};
      for (var i = 0; i < all.length; i++) {
        final x = all[i];
        if (x is Map && mine.containsKey('${x['id']}')) {
          all[i] = mine['${x['id']}']!;
        }
      }
      // A record this teacher just created is not on the server yet.
      for (final s in _students) {
        final id = '${s['id']}';
        final exists = all.any((x) => x is Map && '${x['id']}' == id);
        if (!exists) all.add(s);
      }
      d['students'] = all;
    });
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save — check the connection'),
          behavior: SnackBarBehavior.floating));
    }
  }

  void _addStudent() {
    final name = TextEditingController();
    final pin = TextEditingController();
    final fee = TextEditingController(text: '1200');
    // The class must be picked from the real list, not typed, so a child can
    // never land in a class that does not exist.
    final classes = ((_db['classes'] as List?) ?? [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    String? picked = classes.isNotEmpty ? classes.first : null;
    var showMore = false;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
        title: const Text('New student'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: 'Name (required)',
                      border: OutlineInputBorder())),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: picked,
                decoration: const InputDecoration(
                    labelText: 'Class', border: OutlineInputBorder()),
                items: classes
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setDlg(() => picked = v),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => setDlg(() => showMore = !showMore),
                icon: Icon(showMore ? Icons.expand_less : Icons.expand_more,
                    size: 18),
                label: Text(showMore
                    ? 'Hide the optional fields'
                    : 'Optional: PIN and monthly fee'),
              ),
              if (showMore) ...[
                TextField(
                    controller: pin,
                    decoration: const InputDecoration(
                        labelText: 'PIN (blank = 1234)',
                        border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(
                    controller: fee,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Monthly fee (optional)',
                        border: OutlineInputBorder())),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              // A plain length+1 reuses an id after any delete. Find the
              // highest number actually in use instead.
              var maxN = 0;
              for (final x in _students) {
                final m = RegExp(r'SNI-(\d+)')
                    .firstMatch('${x['id'] ?? ''}');
                final v = int.tryParse(m?.group(1) ?? '') ?? 0;
                if (v > maxN) maxN = v;
              }
              final n = maxN + 1;
              setState(() {
                _students.add({
                  'id': 'SNI-${n.toString().padLeft(3, '0')}',
                  'name': name.text.trim(),
                  'cls': picked ?? '',
                  'pin': pin.text.trim().isEmpty ? '1234' : pin.text.trim(),
                  'mfee': num.tryParse(fee.text) ?? 1200,
                  'paidTotal': 0,
                  'payments': [],
                  'owner': '${widget.teacher['id'] ?? ''}',
                });
              });
              _saveAll();
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
      ),
    );
  }

  void _editStudentFull(int i) {
    _push(StudentFormScreen(
        existing: _students[i], db: _db, students: _students));
  }

  void _editStudent(int i) {
    final s = _students[i];
    final name = TextEditingController(text: '${s['name'] ?? ''}');
    final cls = TextEditingController(text: '${s['cls'] ?? ''}');
    final pin = TextEditingController(text: '${s['pin'] ?? ''}');
    final fee = TextEditingController(text: '${s['mfee'] ?? 1200}');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit student'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              TextField(controller: cls, decoration: const InputDecoration(labelText: 'Class / Batch')),
              TextField(controller: pin, decoration: const InputDecoration(labelText: 'PIN')),
              TextField(controller: fee, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Monthly fee')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() {
                s['name'] = name.text.trim();
                s['cls'] = cls.text.trim();
                s['pin'] = pin.text.trim();
                s['mfee'] = num.tryParse(fee.text) ?? 1200;
              });
              _saveAll();
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _removeStudent(int i) {
    final removed = _students[i];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove student?'),
        content: Text('${removed['name'] ?? ''} will be removed from this list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() => _students.removeAt(i));
              _saveAll();
              Navigator.pop(context);
            },
            child: const Text('Remove', style: TextStyle(color: T.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Admin Panel'),
      backgroundColor: T.canvas,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addStudent,
        backgroundColor: T.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Admission'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [T.navy, T.navy2]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${widget.teacher['name'] ?? 'Admin'}',
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('${widget.teacher['subj'] ?? 'Administrator'} · ${widget.teacher['id'] ?? ''}',
                      style: TextStyle(
                          fontSize: 12, color: Colors.white.withOpacity(0.82))),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.7,
              mainAxisSpacing: 11,
              crossAxisSpacing: 11,
              children: [
                _stat('${_students.length}', 'Students', T.ink),
                _stat(money0(_totDue), 'Total Due', T.red),
                _stat('${(widget.db['teachers'] as List?)?.length ?? 0}', 'Staff', T.ink),
                _stat('${((widget.db['doubts'] as List?) ?? []).length}', 'Doubts', T.ink),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in [
                    ['home', 'Home'],
                    ['students', 'Students'],
                    ['fees', 'Fees'],
                    ['features', 'All features'],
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
            ),
            const SizedBox(height: 14),
            if (_tab == 'features')
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.72,
                children: _features.map((f) {
                  return InkWell(
                    onTap: () => _featureTap(f[0]),
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                              color: T.blue, shape: BoxShape.circle),
                          child: Icon(_ic(f[1]), size: 22, color: T.blueIc),
                        ),
                        const SizedBox(height: 7),
                        Text(f[0],
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF3B4658))),
                      ],
                    ),
                  );
                }).toList(),
              ),
            if (_tab == 'home') ...[
              U.section('QUICK ACTIONS'),
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: T.card,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _quick('New Admission', Icons.person_add_alt_1_rounded, T.violetInk,
                        () => _addStudent()),
                    _quick('Attendance', Icons.fact_check_rounded, T.green,
                        () => _featureTap('Attendance')),
                    _quick('Collect fee', Icons.credit_card_rounded, T.roseInk,
                        () => _featureTap('Fees')),
                    _quick('Notice', Icons.campaign_rounded, T.amberInk,
                        () => _featureTap('Notice Board')),
                  ],
                ),
              ),
              U.section('CLASSES'),
              if (_classes.isEmpty)
                U.card(
                    child: const Text('No classes yet. Add one in Classes.',
                        style: TextStyle(fontSize: 12.5, color: T.dim)))
              else
                // Every class, not just the first six, and "All" counts the
                // whole institute instead of matching nobody.
                ..._classes.map((c) {
                  final inCls = c == 'All'
                      ? _students
                      : _students.where((s) => '${s['cls']}' == c).toList();
                  final n = inCls.length;
                  final d = inCls.fold<double>(0, (a, s) => a + _dueOf(s));
                  return Container(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: T.card,
                    child: Row(children: [
                      Container(
                        width: 36, height: 36,
                        decoration: const BoxDecoration(color: T.greenSoft, shape: BoxShape.circle),
                        child: const Icon(Icons.groups_rounded, size: 18, color: T.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: T.ink)),
                          Text('$n students', style: const TextStyle(fontSize: 11, color: T.dim)),
                        ]),
                      ),
                      Text('₹${d.toStringAsFixed(0)} due',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
                              color: d > 0 ? T.red : T.green)),
                    ]),
                  );
                }),
              U.section('RECENT'),
              U.card(
                child: Column(children: [
                  U.kv('Total students', '${_students.length}'),
                  U.kv('Staff', '${(widget.db['teachers'] as List?)?.length ?? 0}'),
                  U.kv('Doubts waiting', '${((widget.db['doubts'] as List?) ?? []).length}'),
                  U.kv('Outstanding', money0(_totDue)),
                ]),
              ),
            ],
            if ((_tab == 'students' || _tab == 'fees') && _classes.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _classes.map((c) {
                    final on = _clsFilter == c;
                    return Padding(
                      padding: const EdgeInsets.only(right: 7, bottom: 12),
                      child: GestureDetector(
                        onTap: () => setState(() => _clsFilter = c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: on ? T.navy : Colors.white,
                            border: Border.all(
                                color: on ? T.navy : const Color(0xFFE3E8F0)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(c,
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
            if (_tab == 'students' || _tab == 'fees')
              if (_shown.isEmpty)
                U.empty(Icons.person_rounded, 'No Students',
                    'Tap Add student to create the first one.')
              else
                ...List.generate(_shown.length, (i) {
                  final s = _shown[i];
                  final realIndex = _students.indexOf(s);
                  final d = _dueOf(s);
                  return U.card(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFFE8EEF6),
                          child: Text(
                              '${s['name'] ?? '•'}'.trim().isEmpty
                                  ? '•'
                                  : '${s['name']}'.trim()[0].toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: T.navy)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${s['name'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: T.ink)),
                              Text('${s['id'] ?? ''} · Class ${s['cls'] ?? ''}',
                                  style: const TextStyle(fontSize: 11, color: T.dim)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: d > 0 ? T.redSoft : T.greenSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(d > 0 ? money0(d) : 'Clear',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: d > 0 ? T.red : T.green)),
                        ),
                        // The Fees tab is about collecting money, so it offers
                        // Collect. The Students tab is about records, so it
                        // offers edit and delete. Before this both tabs drew the
                        // exact same card, which is why they looked identical.
                        if (_tab == 'fees')
                          TextButton(
                            onPressed: () => _featureTap('Fees'),
                            child: const Text('Collect',
                                style: TextStyle(fontSize: 12)),
                          )
                        else ...[
                          IconButton(
                            icon: const Icon(Icons.edit_outlined,
                                size: 18, color: Color(0xFF94A3B8)),
                            onPressed: () => _editStudentFull(realIndex),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: T.red),
                            onPressed: () => _removeStudent(realIndex),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
          ],
        ),
      ),
    );
  }

  IconData _ic(String k) {
    switch (k) {
      case 'bus': return Icons.directions_bus_rounded;
      case 'due': return Icons.pending_actions_rounded;
      case 'exam': return Icons.assignment_turned_in_rounded;
      case 'health': return Icons.favorite_rounded;
      case 'inbox': return Icons.inbox_rounded;
      case 'library': return Icons.local_library_rounded;
      case 'quiz': return Icons.quiz_rounded;
      case 'suggest': return Icons.mark_email_unread_rounded;
      case 'summary': return Icons.insights_rounded;
      case 'sent': return Icons.outbox_rounded;
      case 'person': return Icons.person_rounded;
      case 'check': return Icons.event_available_rounded;
      case 'money': return Icons.credit_card_rounded;
      case 'receipt': return Icons.receipt_long_rounded;
      case 'hw': return Icons.edit_note_rounded;
      case 'book': return Icons.menu_book_rounded;
      case 'chart': return Icons.bar_chart_rounded;
      case 'table': return Icons.table_chart_rounded;
      case 'bell': return Icons.campaign_rounded;
      case 'photo': return Icons.photo_library_rounded;
      case 'cal': return Icons.calendar_month_rounded;
      case 'notes': return Icons.description_rounded;
      case 'list': return Icons.list_alt_rounded;
      case 'video': return Icons.videocam_rounded;
      case 'chat': return Icons.chat_bubble_rounded;
      case 'camera': return Icons.videocam_off_rounded;
      case 'help': return Icons.help_outline_rounded;
      case 'sheet': return Icons.assignment_rounded;
      case 'meet': return Icons.groups_rounded;
      case 'survey': return Icons.checklist_rounded;
      case 'event': return Icons.event_rounded;
      case 'group': return Icons.groups_2_rounded;
      case 'shield': return Icons.shield_rounded;
      case 'class': return Icons.class_rounded;
      case 'tag': return Icons.sell_rounded;
      case 'off': return Icons.percent_rounded;
      case 'clock': return Icons.schedule_rounded;
      case 'upi': return Icons.account_balance_rounded;
      case 'report': return Icons.assessment_rounded;
      case 'id': return Icons.badge_rounded;
      case 'add': return Icons.person_add_alt_1_rounded;
      case 'up': return Icons.arrow_upward_rounded;
      case 'cloud': return Icons.cloud_upload_rounded;
      case 'notif': return Icons.notifications_active_rounded;
      case 'pin': return Icons.location_on_rounded;
      case 'gear': return Icons.settings_rounded;
      case 'theme': return Icons.palette_rounded;
      case 'lang': return Icons.translate_rounded;
      case 'lock': return Icons.lock_rounded;
      case 'qr': return Icons.qr_code_2_rounded;
      case 'finger': return Icons.fingerprint_rounded;
      case 'out': return Icons.logout_rounded;
      default: return Icons.circle_rounded;
    }
  }

  /// Opens a screen and, when it reports a change, reloads everything from the
  /// server. Without the reload the parent kept its old snapshot, so a save
  /// looked like it vanished the moment you pressed back - which is exactly
  /// what was reported for homework, classwork, timetable, notices, gallery,
  /// quiz, study material, syllabus, calendar, evaluated sheets, PTM, surveys,
  /// events, staff and admins.
  Future<void> _push(Widget page) async {
    final changed = await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => page));
    if (changed == true) await _reload();
  }

  Future<void> _reload() async {
    final fresh = await Api.loadAll();
    if (!mounted) return;
    setState(() {
      _db = fresh;
      _students = _visibleStudents(fresh)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    });
  }

  void _featureTap(String name) {
    if (name == 'Students') {
      _addStudent();
      return;
    }
    // Admission must open the full form. It used to open the same four-field
    // dialog as Students, so a new admission only ever captured a name, a
    // class, a PIN and a fee.
    if (name == 'Attendance') {
      _push(MarkAttendanceScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Exams' || name == 'Reports') {
      _push(EnterMarksScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Notice Board') {
      _push(PublishNoticeScreen(db: _db));
      return;
    }
    if (name == 'Homework') {
      _push(PublishHomeworkScreen(db: _db));
      return;
    }
    if (name == 'Timetable') {
      _push(TimetableEditorScreen(db: _db));
      return;
    }
    if (name == 'Fees') {
      _push(CollectFeeScreen(students: _students, db: _db));
      return;
    }
    // This tile had no handler at all, so tapping it did nothing.
    if (name == 'Sent Items') { _push(SentItemsScreen(db: _db)); return; }
    if (name == 'Homework Inbox') {
      _push(AdminHwSubsScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Receipts') {
      _push(AdminReceiptsScreen(students: _students));
      return;
    }
    if (name == 'Gallery') {
      _push(GalleryUploadScreen(db: _db));
      return;
    }
    if (name == 'Study Center') {
      _push(StudyUploadScreen(db: _db));
      return;
    }
    if (name == 'Classwork') {
      _push(ClassworkAddScreen(db: _db));
      return;
    }
    if (name == 'Events') {
      _push(EventAddScreen(db: _db));
      return;
    }
    if (name == 'Surveys') {
      _push(SurveyAddScreen(db: _db));
      return;
    }
    if (name == 'PTM') {
      _push(PtmAddScreen(db: _db));
      return;
    }
    if (name == 'Staff' || name == 'Admins') {
      _push(StaffScreen(db: _db));
      return;
    }
    if (name == 'Classes') {
      _push(ClassesScreen(db: _db));
      return;
    }
    if (name == 'Fee Heads') {
      _push(FeeHeadsScreen(db: _db));
      return;
    }
    if (name == 'Late Fine') {
      _push(LateFineScreen(db: _db));
      return;
    }
    if (name == 'Promote') {
      _push(PromoteScreen(students: _students, db: _db));
      return;
    }
    if (name == 'ID Cards') {
      _push(IdCardsScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Notifications') {
      _push(NotifyScreen(db: _db));
      return;
    }
    if (name == 'Inbox') {
      _push(StudentNotificationsScreen(db: _db, allClasses: true));
      return;
    }
    if (name == 'Discounts') {
      _push(DiscountsScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Payments') {
      _push(PaymentsScreen(students: _students, db: _db));
      return;
    }
    if (name == 'Reports') {
      _push(ReportsScreen2(students: _students, db: _db));
      return;
    }
    if (name == 'Backup') {
      _push(BackupScreen2(db: _db));
      return;
    }
    if (name == 'Theme') {
      _push(const ThemeScreen());
      return;
    }
    if (name == 'Language') {
      _push(const AdminLanguageScreen());
      return;
    }
    if (name == 'Doubts') {
      _push(AnswerDoubtsScreen(db: _db));
      return;
    }
    if (name == 'Location') { _push(AdminLocationScreen(students: _students)); return; }
    if (name == 'Settings') { _push(AdminSettingsScreen(db: _db)); return; }
    if (name == 'Security') { _push(AdminSecurityScreen(teacher: widget.teacher)); return; }
    if (name == 'Payment QR') {
      _push(PaymentQrScreen(db: _db, teacher: widget.teacher));
      return;
    }
    if (name == 'Biometric') {
      _biometricSheet();
      return;
    }
    if (name == 'Quiz') { _push(AdminQuizScreen(db: _db)); return; }
    if (name == 'Fees Due') { _push(AdminFeesDueScreen(students: _students)); return; }
    if (name == 'Calendar') { _push(AdminCalendarScreen(db: _db)); return; }
    if (name == 'Today Summary') {
      _push(TodaySummaryScreen(db: _db));
      return;
    }
    if (name == 'CCTV') { _push(AdminCctvScreen(db: _db)); return; }
    if (name == 'Live Classes') { _push(AdminLiveScreen(db: _db)); return; }
    if (name == 'Messages') { _push(AdminMessagesScreen(db: _db, students: _students)); return; }
    if (name == 'Library') { _push(AdminLibraryScreen(db: _db, students: _students)); return; }
    if (name == 'Transport') { _push(AdminTransportScreen(db: _db, students: _students)); return; }
    if (name == 'Health Records') { _push(AdminHealthScreen(students: _students)); return; }
    if (name == 'Suggestion Box') { _push(SuggestionBoxScreen(db: _db, canModerate: true)); return; }
    if (name == 'Online Exams') { _push(AdminOnlineExamScreen(db: _db)); return; }
    if (name == 'Syllabus') { _push(AdminSyllabusScreen(db: _db)); return; }
    if (name == 'Evaluated Sheets') { _push(AdminSheetsScreen(db: _db)); return; }
    if (name == 'Logout') { _push(const AdminLogoutScreen()); return; }

    if (name == 'Logout') {
      setState(() {});
      return;
    }
    final f = _features.firstWhere((x) => x[0] == name);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${f[0]} — ${f[2]}'),
      behavior: SnackBarBehavior.floating,
    ));
  }


  /// Admin biometric on/off. The login screen already had a fingerprint
  /// button and told the user to enable it "inside the app", but there was no
  /// way to do that here.
  void _biometricSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => FutureBuilder<bool>(
          future: Session.bioEnabled(),
          builder: (ctx, snap) {
            final on = snap.data ?? false;
            return SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: const Text('Biometric Login'),
              subtitle: Text(on
                  ? 'Enabled - the fingerprint button on the login screen works'
                  : 'Tap to enable fingerprint login'),
              value: on,
              onChanged: (v) async {
                if (v) {
                  await Session.enableBio(
                      '${widget.teacher['id']}', '${widget.teacher['pin'] ?? ''}');
                } else {
                  await Session.disableBio();
                }
                setSheet(() {});
              },
            );
          },
        ),
      ),
    );
  }

  Widget _quick(String label, IconData ic, Color col, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                  color: col.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13)),
              child: Icon(ic, size: 21, color: col),
            ),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w700, color: T.ink)),
          ]),
        ),
      ),
    );
  }

  Widget _stat(String n, String l, Color c) => Container(
        decoration: T.card,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(n,
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.w800, color: c)),
            const SizedBox(height: 5),
            Text(l,
                style: const TextStyle(
                    fontSize: 11, color: T.dim, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
