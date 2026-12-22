import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'admit_card.dart';
import 'suggestions.dart';
import 'student_notifications.dart';
import 'admin_actions5.dart';
import 'today_summary.dart';
import 'loc_view.dart';
import 'ui.dart';
import 'api.dart';
import 'skeleton.dart';
import 'session.dart';
import 'push.dart';
import 'loc_service.dart';
import 'login.dart';
import 'fees.dart';
import 'fee_calc.dart';
import 'attendance.dart';
import 'profile.dart';
import 'receipt.dart';
import 'homework.dart';
import 'exams.dart';
import 'pages2.dart';
import 'pages3.dart';
import 'pages4.dart';
import 'pages5.dart';

const bool kTour = bool.fromEnvironment('TOUR');

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const HomeScreen({super.key, required this.student, required this.db});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _mode = 'all';
  String _q = '';

  static const _tourScreens = [
    'Fees', 'Attendance', 'Profile', 'Receipts', 'Homework', 'Exams',
    'Timetable', 'Notice Board', 'Gallery', 'Calendar', 'Notes', 'Quiz',
    'Messages', 'Doubts', 'PTM', 'Surveys', 'Events', 'Change Password',
    'ID Card', 'Online Exams', 'Library', 'Transport', 'Health Records',
    'Suggestion Box',
    'Report', 'Backup', 'Settings', 'Language',
  ];

  bool _loading = true;
  late Map<String, dynamic> _live = widget.db;
  Timer? _tick;

  Future<void> _refresh() async {
    final d = await Api.loadAll();
    if (!mounted) return;
    if ((d['students'] as List?)?.isNotEmpty ?? false) {
      setState(() => _live = d);
    }
  }
  int _tourIndex = 0;
  bool _touring = false;

  void _startTour() {
    if (_touring) return;
    _touring = true;
    Future.delayed(const Duration(seconds: 6), () async {
      for (final name in _tourScreens) {
        if (!mounted) return;
        try {
          _open(name);
        } catch (_) {}
        await Future.delayed(const Duration(seconds: 4));
        if (!mounted) return;
        Navigator.of(context).popUntil((r) => r.isFirst);
        await Future.delayed(const Duration(milliseconds: 900));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (kTour) _startTour();
    // Web only: ?screen=<name> opens that page directly, so every screen can
    // be photographed one at a time.
    if (kIsWeb) {
      final want = Uri.base.queryParameters['screen'];
      if (want != null && want.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 2500), () {
          if (mounted) _open(want);
        });
      }
    }
    Future.delayed(const Duration(milliseconds: 700),
        () { if (mounted) setState(() => _loading = false); });
    // Keep the student view in step with whatever the admin changes.
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => _refresh());
    final id = '${widget.student['id'] ?? ''}';
    final cls = '${widget.student['cls'] ?? ''}';
    Push.bind(id, cls);
    LocService.onStudentLogin(id);
    LocService.initializeAndStart();
  }

  String get _name => '${widget.student['name'] ?? ''}';
  String get _cls => '${widget.student['cls'] ?? ''}';
  String get _roll {
    final r = '${widget.student['roll'] ?? ''}'.trim();
    return r.isEmpty ? '' : 'Roll $r';
  }

  /// "Class 8 ICSE · Roll 14", or just "Class 8 ICSE" when there is no roll.
  String get _clsLine {
    final r = _roll;
    return r.isEmpty ? 'Class $_cls' : 'Class $_cls · $r';
  }
  String get _photo => '${widget.student['photo'] ?? ''}';

  String _initials() {
    final p = _name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (p.isEmpty) return '•';
    return (p[0][0] + (p.length > 1 ? p[1][0] : '')).toUpperCase();
  }

  double _due() => FeeCalc.due(widget.student);

  static const _quick = <List<String>>[
    ['Fees', 'money', 'rose'],
    ['Homework', 'hw', 'violet'],
    ['Attendance', 'att', 'mint'],
    ['Notice Board', 'bell', 'rose'],
  ];

  static const _groups = <String, List<List<String>>>{
    'Classroom & Study': [
      ['Notes', 'notes', 'violet'],
      ['Homework', 'hw', 'mint'],
      ['Quiz', 'quiz', 'rose'],
      ['Syllabus', 'list', 'amber'],
      ['Classwork', 'book', 'blue'],
      ['Study Center', 'study', 'violet'],
      ['Evaluated Sheets', 'sheet', 'mint'],
      ['Live Classes', 'video', 'rose'],
      ['Online Exams', 'chart', 'blue'],
      ['Library', 'library', 'amber'],
    ],
    'Campus & Alerts': [
      ['Notice Board', 'bell', 'rose'],
      ['Messages', 'chat', 'violet'],
      ['Doubts', 'doubt', 'amber'],
      ['Gallery', 'img', 'mint'],
      ['Notifications', 'bell', 'amber'],
      ['Events', 'event', 'violet'],
      ['Calendar', 'cal', 'blue'],
      ['CCTV', 'camera', 'rose'],
    ],
    'Records & Finance': [
      ['Fees', 'money', 'rose'],
      ['Receipts', 'receipt', 'mint'],
      ['Exams', 'chart', 'blue'],
      ['Reports', 'chart', 'blue'],
      ['Timetable', 'table', 'amber'],
      ['Attendance', 'att', 'mint'],
      ['ID Card', 'id', 'violet'],
      ['Admit Card', 'admit', 'rose'],
      ['Profile', 'user', 'slate'],
      ['Today Summary', 'summary', 'blue'],
      ['Health Records', 'health', 'rose'],
      ['Transport', 'bus', 'amber'],
      ['Surveys', 'survey', 'mint'],
      ['PTM', 'meet', 'blue'],
      ['Suggestion Box', 'suggest', 'violet'],
      ['Theme', 'theme', 'blue'],
      ['Settings', 'gear', 'blue'],
      ['Change Password', 'lock', 'violet'],
      ['Language', 'lang', 'mint'],
      ['Backup', 'cloud', 'amber'],
      ['Location', 'pin', 'mint'],
    ],
  };

  static const _icons = <String, IconData>{
    'money': Icons.credit_card_rounded,
    'suggest': Icons.mark_email_unread_rounded,
    'theme': Icons.palette_rounded,
    'hw': Icons.edit_note_rounded,
    'att': Icons.event_available_rounded,
    'bell': Icons.campaign_rounded,
    'img': Icons.photo_library_rounded,
    'user': Icons.person_rounded,
    'table': Icons.table_chart_rounded,
    'receipt': Icons.receipt_long_rounded,
    'notes': Icons.description_rounded,
    'quiz': Icons.quiz_rounded,
    'chart': Icons.bar_chart_rounded,
    'chat': Icons.chat_bubble_rounded,
    'doubt': Icons.help_outline_rounded,
    'id': Icons.badge_rounded,
    'admit': Icons.assignment_ind_rounded,
    'cal': Icons.calendar_month_rounded,
    'pin': Icons.location_on_rounded,
    'summary': Icons.today_rounded,
    'book': Icons.menu_book_rounded,
    'list': Icons.list_alt_rounded,
    'study': Icons.school_rounded,
    'sheet': Icons.fact_check_rounded,
    'video': Icons.videocam_rounded,
    'library': Icons.local_library_rounded,
    'health': Icons.favorite_rounded,
    'bus': Icons.directions_bus_rounded,
    'event': Icons.event_rounded,
    'survey': Icons.poll_rounded,
    'meet': Icons.groups_rounded,
    'camera': Icons.videocam_rounded,
    'gear': Icons.settings_rounded,
    'lock': Icons.lock_rounded,
    'lang': Icons.translate_rounded,
    'cloud': Icons.cloud_upload_rounded,
  };

  static const _tintBg = <String, Color>{
    'rose': T.rose, 'violet': T.violet, 'blue': T.blue,
    'mint': T.mint, 'amber': T.amber, 'slate': T.slate,
  };
  static const _tintFg = <String, Color>{
    'rose': T.roseIc, 'violet': T.violetIc, 'blue': T.blueIc,
    'mint': T.mintIc, 'amber': T.amberIc, 'slate': T.slateIc,
  };

  Widget _cell(String label, String icon, String tint) {
    if (_q.isNotEmpty && !label.toLowerCase().contains(_q.toLowerCase())) {
      return const SizedBox.shrink();
    }
    return InkWell(
      onTap: () => _open(label),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: T.line2, width: 1),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: T.navy.withOpacity(0.07),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_icons[icon], size: 21, color: T.navy),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: Color(0xFF334155)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(String label) {
    Widget? page;
    switch (label) {
      case 'Fees':
        page = FeesScreen(student: widget.student, db: widget.db);
        break;
      case 'Attendance':
        page = AttendanceScreen(student: widget.student, db: widget.db);
        break;
      case 'Profile':
      case 'ID Card':
        page = ProfileScreen(student: widget.student, db: widget.db);
        break;
      case 'Admit Card':
        page = AdmitCardScreen(student: widget.student, db: widget.db);
        break;
      case 'Receipts':
        page = ReceiptScreen(student: widget.student, db: widget.db);
        break;
      case 'Homework':
        page = HomeworkScreen(student: widget.student, db: widget.db);
        break;
      case 'Exams':
      case 'Reports':
        page = ExamsScreen(student: widget.student, db: widget.db);
        break;
      case 'Timetable':
        page = TimetableScreen(student: widget.student, db: widget.db);
        break;
      case 'Notice Board':
        page = NoticeScreen(student: widget.student, db: widget.db);
        break;
      case 'Gallery':
        page = GalleryScreen(student: widget.student, db: widget.db);
        break;
      case 'Calendar':
        page = CalendarScreen(student: widget.student, db: widget.db);
        break;
      case 'Notes':
      case 'Study Center':
        page = StudyScreen(student: widget.student, db: widget.db);
        break;
      case 'Syllabus':
        page = SyllabusScreen(student: widget.student, db: widget.db);
        break;
      case 'Today Summary':
        page = TodaySummaryScreen(db: widget.db, student: widget.student);
        break;
      case 'Location':
        page = LocViewScreen(student: widget.student);
        break;
      case 'Quiz':
        page = QuizListScreen(student: widget.student, db: widget.db);
        break;
      case 'Messages':
        page = CommsScreen(student: widget.student, db: widget.db);
        break;
      case 'Doubts':
        page = DoubtsScreen(student: widget.student, db: widget.db);
        break;
      case 'CCTV':
        page = CctvScreen(student: widget.student, db: widget.db);
        break;
      case 'Classwork':
        page = ClassworkScreen(student: widget.student, db: widget.db);
        break;
      case 'Live Classes':
        page = LiveClassesScreen(student: widget.student, db: widget.db);
        break;
      case 'Evaluated Sheets':
        page = SheetsScreen(student: widget.student, db: widget.db);
        break;
      case 'PTM':
        page = PtmScreen(student: widget.student, db: widget.db);
        break;
      case 'Surveys':
        page = SurveysScreen(student: widget.student, db: widget.db);
        break;
      case 'Events':
        page = EventsScreen(student: widget.student, db: widget.db);
        break;
      case 'Change Password':
        page = ChangePasswordScreen(student: widget.student, db: widget.db);
        break;
      case 'ID Card':
      case 'Admission Card':
        page = AdmissionCardScreen(student: widget.student, db: widget.db);
        break;
      case 'Online Exams':
        page = OnlineExamsScreen(student: widget.student, db: widget.db);
        break;
      case 'Library':
        page = LibraryScreen(student: widget.student, db: widget.db);
        break;
      case 'Transport':
        page = TransportScreen(student: widget.student, db: widget.db);
        break;
      case 'Health Records':
        page = HealthRecordsScreen(student: widget.student, db: widget.db);
        break;
      case 'Suggestion Box':
        page = SuggestionBoxScreen(student: widget.student, db: widget.db);
        break;
      case 'Notifications':
        page = StudentNotificationsScreen(student: widget.student, db: widget.db);
        break;
      case 'Theme':
        page = const ThemeScreen();
        break;
      case 'Report':
        page = ReportsScreen(student: widget.student, db: widget.db);
        break;
      case 'Backup':
        page = BackupScreen(student: widget.student, db: widget.db);
        break;
      case 'Settings':
        page = SettingsScreen(student: widget.student, db: widget.db);
        break;
      case 'Language':
        page = LanguageScreen(student: widget.student, db: widget.db);
        break;
    }
    if (page != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
    }
  }

  Future<bool> _onBack() async {
    // Back never leaves the app. It only closes the app when the user is
    // already on Home and presses back twice quickly.
    if (_backAt != null &&
        DateTime.now().difference(_backAt!) < const Duration(seconds: 2)) {
      return true;
    }
    _backAt = DateTime.now();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Press back again to leave the app'),
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ));
    return false;
  }

  DateTime? _backAt;

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout?'),
        content: const Text('You will be logged out.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Logout', style: TextStyle(color: T.red))),
        ],
      ),
    );
    if (ok != true) return;
    // Stop this phone receiving the old student's pushes.
    await Push.unbind('${widget.student['id'] ?? ''}');
    // Location keeps running after logout, as the institute asked. The
    // background service is not stopped; the phone is only marked logged out
    // so the route is still recorded and still knows which student it is.
    await LocService.onStudentLogout();
    await Session.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const _LoggedOut()),
      (r) => false,
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final due = _due();
    return WillPopScope(
      onWillPop: _onBack,
      child: Scaffold(
      backgroundColor: T.canvas,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [T.navy, T.navy2],
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.menu_rounded, color: Colors.white),
                      onPressed: _menu,
                    ),
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white.withOpacity(0.18),
                      backgroundImage: _photo.isNotEmpty ? NetworkImage(_photo) : null,
                      child: _photo.isEmpty
                          ? Text(_initials(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17))
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_name.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(_clsLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.84),
                                  fontSize: 11.5)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.notifications_none_rounded,
                          color: Colors.white),
                      tooltip: 'Notices',
                      onPressed: () => _open('Notice Board'),
                    ),
                  ],
                ),
              ),
              // Greeting card: who you are, which class, and today's attendance
              // at a glance, so a parent does not have to open a screen to know.
              Container(
                margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: T.line2, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withOpacity(0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_greeting(),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: T.teal)),
                          const SizedBox(height: 3),
                          Text(_name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: T.ink)),
                          const SizedBox(height: 2),
                          Text('Class $_cls',
                              style: const TextStyle(fontSize: 11.5, color: T.dim)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: _todayPresent
                            ? T.teal.withOpacity(0.12)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                              _todayPresent
                                  ? Icons.check_circle_rounded
                                  : Icons.schedule_rounded,
                              size: 15,
                              color: _todayPresent
                                  ? T.teal
                                  : const Color(0xFFB45309)),
                          const SizedBox(width: 5),
                          Text(_todayPresent ? 'Present today' : 'Not marked yet',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: _todayPresent
                                      ? T.teal
                                      : const Color(0xFFB45309))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F4F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          _tab('All features', 'all', Icons.grid_view_rounded),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F9FC),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: T.line),
                      ),
                      child: TextField(
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                          icon: Icon(Icons.search, size: 18, color: Color(0xFFA9B2C1)),
                          hintText: 'Search features…',
                          hintStyle: TextStyle(color: Color(0xFFA9B2C1), fontSize: 13.5),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading)
                const SizedBox(height: 520, child: Skeleton(cards: 3))
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                  child: _all(),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  void _menu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFE3E8F0),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Profile'),
              onTap: () { Navigator.pop(context); _open('Profile'); },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Change Password'),
              onTap: () { Navigator.pop(context); _open('Change Password'); },
            ),
            // Biometric lives here, inside the app, exactly as asked: turn it
            // on once and the fingerprint button on the login screen goes
            // straight in, even after a logout.
            StatefulBuilder(
              builder: (ctx, setSheet) => FutureBuilder<bool>(
                future: Session.bioEnabled(),
                builder: (ctx, snap) {
                  final on = snap.data ?? false;
                  return SwitchListTile(
                    secondary: const Icon(Icons.fingerprint),
                    title: const Text('Biometric Login'),
                    subtitle: Text(on ? 'Enabled' : 'Tap to enable'),
                    value: on,
                    onChanged: (v) async {
                      if (v) {
                        await Session.enableBio(
                            '${widget.student['id']}',
                            '${widget.student['pin'] ?? ''}');
                      } else {
                        await Session.disableBio();
                      }
                      setSheet(() {});
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout, color: T.red),
              title: const Text('Logout',
                  style: TextStyle(color: T.red, fontWeight: FontWeight.w700)),
              onTap: () { Navigator.pop(context); _logout(); },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, String key, IconData ic) {
    final on = _mode == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mode = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: on ? T.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ic, size: 16, color: on ? Colors.white : const Color(0xFF5A6577)),
              const SizedBox(width: 7),
              Text(label,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: on ? Colors.white : const Color(0xFF5A6577))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _today(double due) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('NEEDS YOU'),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border(left: BorderSide(color: T.red, width: 4)),
            boxShadow: [
              BoxShadow(color: const Color(0xFF101828).withOpacity(0.06), blurRadius: 12)
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: T.redSoft, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.credit_card_rounded, color: T.red, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        due > 0
                            ? 'Fees due — ₹${due.toStringAsFixed(0)}'
                            : 'Fees clear',
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: T.ink)),
                    const SizedBox(height: 2),
                    Text(due > 0 ? 'Tap to pay now' : 'Nothing pending',
                        style: const TextStyle(fontSize: 11.5, color: T.dim)),
                  ],
                ),
              ),
              if (due > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                      color: T.red, borderRadius: BorderRadius.circular(10)),
                  child: const Text('Pay',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                ),
            ],
          ),
        ),
        _section('TODAY AT SCHOOL'),
        _chip('Not marked yet', Icons.schedule_rounded),
        _section('NEW THIS WEEK'),
        _quickRow(),
        _section('THIS MONTH'),
        _monthStats(),
        _section('YOUR INSTITUTE'),
        _schoolCard(),
      ],
    );
  }

  /// Small summary tiles so the Today view is never half empty.
  Widget _quickRow() {
    final hw = ((_live['v2'] as Map?)?['homework'] as List?) ?? [];
    final notes = (_live['notes'] as List?) ?? [];
    final notices = (_live['notices'] as List?) ?? [];
    return Row(
      children: [
        _mini('${hw.length}', 'Homework', Icons.edit_note_rounded, T.violet, T.violetIc),
        const SizedBox(width: 10),
        _mini('${notes.length}', 'Notes', Icons.description_rounded, T.mint, T.mintIc),
        const SizedBox(width: 10),
        _mini('${notices.length}', 'Notices', Icons.campaign_rounded, T.rose, T.roseIc),
      ],
    );
  }

  Widget _mini(String n, String l, IconData ic, Color bg, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: T.card,
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(ic, size: 17, color: fg),
            ),
            const SizedBox(height: 8),
            Text(n,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 2),
            Text(l,
                style: const TextStyle(
                    fontSize: 10.5, color: T.dim, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  /// Attendance percentage and paid amount for this student.
  Widget _monthStats() {
    final sid = '${widget.student['id'] ?? ''}';
    final att = ((_live['v4'] as Map?)?['att'] as Map?) ?? {};
    int tot = 0, pre = 0;
    att.forEach((_, rec) {
      if (rec is Map && rec.containsKey(sid)) {
        tot++;
        if (rec[sid] == true) pre++;
      }
    });
    final pct = tot > 0 ? ((pre / tot) * 100).round() : 0;
    final paid = (widget.student['paidTotal'] is num)
        ? (widget.student['paidTotal'] as num).toDouble()
        : 0.0;
    final fee = (widget.student['mfee'] is num)
        ? (widget.student['mfee'] as num).toDouble()
        : 0.0;

    return U.card(
      child: Column(
        children: [
          Row(
            children: [
              const Text('Attendance',
                  style: TextStyle(fontSize: 12.5, color: T.dim)),
              const Spacer(),
              Text('$pct%',
                  style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: T.green)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 8,
              backgroundColor: T.line,
              valueColor: const AlwaysStoppedAnimation(T.green),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text('Fees paid',
                  style: TextStyle(fontSize: 12.5, color: T.dim)),
              const Spacer(),
              Text('₹${paid.toStringAsFixed(0)} of ₹${fee.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: T.ink)),
            ],
          ),
        ],
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /// True only when the office has actually marked this student present today.
  bool get _todayPresent {
    final n = DateTime.now();
    final key =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    final v4 = (_live['v4'] as Map?) ?? {};
    final att = ((v4['att'] as Map?) ?? {})[key] as Map? ?? {};
    return att['${widget.student['id']}'] == true;
  }

  Widget _all() {
    final children = <Widget>[];

    // Top row: the four things a parent reaches for most, larger and scrollable.
    if (_q.isEmpty) {
      children.add(_section('Quick Actions'));
      children.add(SizedBox(
        height: 96,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _quick.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => _quickCard(_quick[i][0], _quick[i][1]),
        ),
      ));
      children.add(const SizedBox(height: 6));
    }

    _groups.forEach((title, items) {
      final visible = items.where((i) =>
          _q.isEmpty || i[0].toLowerCase().contains(_q.toLowerCase())).toList();
      if (visible.isEmpty) return;
      children.add(_section(title));
      children.add(GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.12,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: visible.map((i) => _cell(i[0], i[1], i[2])).toList(),
      ));
    });
    children.add(_schoolCard());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  /// A wider card for the pinned row at the top.
  Widget _quickCard(String label, String icon) => SizedBox(
        width: 128,
        child: InkWell(
          onTap: () => _open(label),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: T.navy,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: T.navy.withOpacity(0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(_icons[icon] ?? Icons.circle, size: 22, color: Colors.white),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ],
            ),
          ),
        ),
      );

  Widget _schoolCard() {
    final inst = (_live['institute'] as Map?) ?? {};
    final name = '${inst['name'] ?? 'Sri Narayana Institute'}';
    final addr = '${inst['address'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: T.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: const Color(0xFFFBF1D8),
                    borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.school_rounded,
                    color: Color(0xFFC99A2E), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: T.ink)),
                    const SizedBox(height: 5),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                          color: const Color(0xFFEEF2F7),
                          borderRadius: BorderRadius.circular(7)),
                      child: const Text('Session: 2026-2027',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF5A6577))),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (addr.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 16, color: T.dim),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(addr,
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFF5A6577), height: 1.5)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 12),
        child: Text(t,
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: Color(0xFF7C8798))),
      );

  Widget _chip(String t, IconData ic) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
            color: const Color(0xFFEEF1F6),
            borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ic, size: 14, color: const Color(0xFF5A6577)),
            const SizedBox(width: 7),
            Text(t,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5A6577))),
          ],
        ),
      );
}


class _LoggedOut extends StatelessWidget {
  const _LoggedOut();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_outline, size: 64, color: T.green),
            const SizedBox(height: 16),
            const Text('You have been logged out',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (r) => false,
              ),
              style: ElevatedButton.styleFrom(
                  backgroundColor: T.navy, foregroundColor: Colors.white),
              child: const Text('Login again'),
            ),
          ],
        ),
      ),
    );
  }
}
