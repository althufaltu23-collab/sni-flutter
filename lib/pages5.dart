import 'package:flutter/material.dart';
import 'theme.dart';
import 'receipt_pdf.dart';
import 'opener.dart';
import 'theme_live.dart';
import 'exams.dart';
import 'ui.dart';
import 'locale.dart';
import 'services.dart';

/// The eight screens that were still missing:
/// Online Exams, Library, Transport, Health Records, Reports, Backup, Settings, Language.

class OnlineExamsScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const OnlineExamsScreen({super.key, required this.student, required this.db});
  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final cls = '${student['cls'] ?? ''}';
    final list = ((v2['onlineExams'] as List?) ?? []).whereType<Map>().where((x) {
      final c = '${x['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
    return Scaffold(
      appBar: U.header(context, 'Online Exams'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.laptop_rounded, 'No Online Exams',
              'Online tests will appear here when your teacher publishes one.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('FOR ${cls.toUpperCase()}'),
              ...list.map((x) {
                final hasQs = ((x['questions'] as List?) ?? []).isNotEmpty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${x['title']}',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                        Text('${x['subject'] ?? ''} · ${(x['questions'] as List?)?.length ?? 0} questions',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                      ]),
                    ),
                    if (hasQs)
                      ElevatedButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => QuizTakeScreen(
                                    student: student,
                                    db: db,
                                    quiz: Map<String, dynamic>.from(x)))),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: LiveTheme.primary.value,
                            foregroundColor: Colors.white),
                        child: const Text('Start'),
                      )
                    else
                      OutlinedButton(
                        onPressed: () => Opener.open('${x['link'] ?? ''}'),
                        child: const Text('Open'),
                      ),
                  ]),
                );
              }),
            ]),
    );
  }
}

class LibraryScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const LibraryScreen({super.key, required this.student, required this.db});
  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final all = (v2['library'] as List?) ?? [];
    // Only the books actually issued to this student, never anyone else's.
    final mine = all
        .whereType<Map>()
        .where((b) => '${b['sid'] ?? ''}' == '${student['id']}')
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Library'),
      backgroundColor: T.canvas,
      body: mine.isEmpty
          ? U.empty(Icons.local_library_rounded, 'No Books Issued',
              'A book appears here once the library issues one to you.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('YOUR BOOKS'),
              ...mine.map((b) => Container(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.all(14),
                    decoration: T.card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${b['title']}',
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                      Text('${b['author'] ?? ''}',
                          style: const TextStyle(fontSize: 11, color: T.dim)),
                      const SizedBox(height: 6),
                      Row(children: [
                        Text('Issued ${b['issued'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                        const Spacer(),
                        Text('Due ${b['due'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: T.red)),
                      ]),
                    ]),
                  )),
            ]),
    );
  }
}

class TransportScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const TransportScreen({super.key, required this.student, required this.db});
  @override
  Widget build(BuildContext context) {
    final bus = '${student['bus'] ?? ''}';
    final route = '${student['route'] ?? ''}';
    final stop = '${student['stop'] ?? ''}';
    final empty = bus.isEmpty && route.isEmpty && stop.isEmpty;
    return Scaffold(
      appBar: U.header(context, 'Transport'),
      backgroundColor: T.canvas,
      body: empty
          ? U.empty(Icons.directions_bus_rounded, 'No Transport',
              'Bus route and stop details will appear here if you use institute transport.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: U.card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bus details',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                    const SizedBox(height: 10),
                    U.kv('Bus', bus),
                    U.kv('Route', route),
                    U.kv('Stop', stop),
                  ],
                ),
              ),
            ),
    );
  }
}

class HealthRecordsScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const HealthRecordsScreen({super.key, required this.student, required this.db});

  String g(String k) => '${student[k] ?? ''}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Health Records'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: U.card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Medical details',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
              const SizedBox(height: 10),
              U.kv('Blood Group', g('blood')),
              U.kv('Height', g('height')),
              U.kv('Weight', g('weight')),
              U.kv('Allergies', g('allergies')),
              U.kv('Medical History', g('medical')),
              U.kv('Emergency Contact', g('emergency')),
            ],
          ),
        ),
      ),
    );
  }
}

class ReportsScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ReportsScreen({super.key, required this.student, required this.db});
  @override
  Widget build(BuildContext context) {
    final v2 = (db['v2'] as Map?) ?? {};
    final list = ((v2['marks'] as List?) ?? [])
        .where((m) => m is Map && '${m['sid'] ?? ''}' == '${student['id'] ?? ''}')
        .toList();
    return Scaffold(
      appBar: U.header(context, 'Reports'),
      backgroundColor: T.canvas,
      body: list.isEmpty
          ? U.empty(Icons.assessment_rounded, 'No Reports Yet',
              'Your monthly and term reports will appear here.')
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final att = ((db['v4'] as Map?) ?? {})['att'] as Map? ?? {};
                          var present = 0, total = 0;
                          for (final day in att.values) {
                            if (day is Map && day.containsKey('${student['id']}')) {
                              total++;
                              if (day['${student['id']}'] == true) present++;
                            }
                          }
                          final bytes = await ReceiptPdf.buildReport(
                            student: student,
                            marks: list,
                            present: present,
                            totalDays: total,
                            instituteName:
                                '${((db['institute'] as Map?) ?? {})['name'] ?? 'Sri Narayana Institute'}',
                          );
                          await ReceiptPdf.saveAndShare(
                              bytes, 'Report-${student['id']}.pdf');
                        },
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text('Download report as PDF'),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: T.navy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13)),
                      ),
                    ),
                  ),
                  ...list.map((m) {
                  final x = Map<String, dynamic>.from(m as Map);
                  return U.card(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${x['test'] ?? 'Test'} — ${x['subj'] ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                              const SizedBox(height: 4),
                              Text(niceDate(x['date']),
                                  style: const TextStyle(fontSize: 11, color: T.dim)),
                            ],
                          ),
                        ),
                        Text('${x['score'] ?? ''}/${x['max'] ?? 100}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: T.navy)),
                      ],
                    ),
                  );
                  }).toList(),
                ],
              ),
            ),
    );
  }
}

class BackupScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const BackupScreen({super.key, required this.student, required this.db});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Backup'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: U.card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Your data is safe',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
              const SizedBox(height: 8),
              const Text(
                  'Everything is stored on the institute server. Nothing is deleted from this phone or from the server automatically.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF5A6577), height: 1.55)),
              const SizedBox(height: 16),
              const Divider(height: 24, color: T.line),
              U.kv('Server', 'Firebase'),
              U.kv('Photos and files', 'Cloudinary'),
              U.kv('Notifications', 'Cloudflare'),
              U.kv('Students on server', '${((db['students'] as List?) ?? []).length}'),
              U.kv('Auto delete', 'Never'),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const SettingsScreen({super.key, required this.student, required this.db});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _pushState = 'Checking…';

  Map<String, dynamic> get student => widget.student;
  Map<String, dynamic> get db => widget.db;

  @override
  void initState() {
    super.initState();
    Services.workerAlive().then((ok) {
      if (mounted) setState(() => _pushState = ok ? 'Connected' : 'Not reachable');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Settings'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          children: [
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Account',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 10),
                  U.kv('Student ID', '${student['id'] ?? ''}'),
                  U.kv('Name', '${student['name'] ?? ''}'),
                  U.kv('Class', '${student['cls'] ?? ''}'),
                ],
              ),
            ),
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Notifications',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 8),
                  U.kv('Push server', _pushState),
                  const SizedBox(height: 6),
                  const Text(
                      'You will receive notices, homework and fee reminders as push notifications.',
                      style: TextStyle(fontSize: 13, color: Color(0xFF5A6577), height: 1.55)),
                ],
              ),
            ),
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('About',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 10),
                  U.kv('App', 'Sri Narayana Institute'),
                  U.kv('Version', '1.0.0'),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => PrivacyScreen(
                                  student: student, db: db))),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: T.navy,
                        side: const BorderSide(color: Color(0xFFC7D2E0), width: 1.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('PRIVACY POLICY'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LanguageScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const LanguageScreen({super.key, required this.student, required this.db});
  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  // Only English is actually wired through the app. The Hindi and Bengali
  // rows used to switch a stored value that no screen ever read, so choosing
  // them changed nothing - a control that lied. They are marked as coming
  // rather than offered as if they worked.
  // Hindi and Bengali were listed but never actually translated anything, so
  // they are gone rather than left as dead options.
  static const _langs = <List<dynamic>>[
    ['English', 'en', true],
  ];
  String get _sel => AppLang.code;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Language'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          children: [
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose language',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 6),
                  const Text('English is the app language.',
                      style: TextStyle(fontSize: 12.5, color: T.dim, height: 1.5)),
                  const SizedBox(height: 14),
                  ..._langs.map((l) => InkWell(
                        onTap: () {
                          if (l[2] != true) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('Hindi and Bengali are not ready yet'),
                                behavior: SnackBarBehavior.floating));
                            return;
                          }
                          AppLang.set(l[1]);
                          setState(() {});
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(l[0],
                                    style: const TextStyle(
                                        fontSize: 14, color: T.ink)),
                              ),
                              Icon(
                                _sel == l[1]
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 20,
                                color: _sel == l[1] ? T.navy : const Color(0xFFCBD5E1),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _cards(List list, String titleKey, String subKey) {
  return SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
    child: Column(
      children: list.map((x) {
        final m = (x is Map) ? Map<String, dynamic>.from(x) : <String, dynamic>{};
        return U.card(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${m[titleKey] ?? ''}',
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: T.ink)),
                    if ('${m[subKey] ?? ''}'.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('${m[subKey]}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
            ],
          ),
        );
      }).toList(),
    ),
  );
}


class PrivacyScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const PrivacyScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    const body = """
Sri Narayana Institute stores the information needed to run the institute:
the student's name, class, roll number, guardian contact and fee records.

Where the data lives
- Student records and fees are kept on the institute's Firebase database.
- Photos and files you upload go to Cloudinary and only the link is stored.
- Push notifications are sent through Cloudflare.

What is never collected
- We do not read your SMS.
- We do not collect contacts, call logs or browsing history.
- We do not sell or share your data with anybody.

Location
Location is read only when a screen needs it, and only to show the student's
position to the institute. It is not tracked continuously.

Your control
You can change your PIN at any time from Security and Password.
You can ask the institute office to delete your account and all its data.

Contact
For any privacy question, contact the institute office.
""";
    return Scaffold(
      appBar: U.header(context, 'Privacy Policy'),
      backgroundColor: T.canvas,
      body: const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 96),
        child: Text(body,
            style: TextStyle(fontSize: 13, color: Color(0xFF3B4658), height: 1.6)),
      ),
    );
  }
}
