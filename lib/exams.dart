import 'package:flutter/material.dart';
import 'theme.dart';
import 'theme_live.dart';
import 'store.dart';
import 'ui.dart';

class ExamsScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ExamsScreen({super.key, required this.student, required this.db});
  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final rows = <List<String>>[];
    final cls = '${widget.student['cls'] ?? ''}';
    for (final q in ((widget.db['quizzes'] as List?) ?? [])) {
      if (q is! Map) continue;
      final c = '${q['cls'] ?? ''}';
      if (c.isNotEmpty && c.toLowerCase() != 'all' && c != cls) continue;
      rows.add(['${q['title'] ?? q['name'] ?? 'Exam'}', niceDate(q['date'])]);
    }
    final v2 = (widget.db['v2'] as Map?) ?? {};
    for (final m in ((v2['marks'] as List?) ?? [])) {
      if (m is! Map) continue;
      if ('${m['sid'] ?? ''}' != '${widget.student['id'] ?? ''}') continue;
      rows.add([
        '${m['test'] ?? 'Test'} — ${m['subj'] ?? ''}',
        '${niceDate(m['date'])} · ${m['score'] ?? ''}/${m['max'] ?? 100}'
      ]);
    }
    final list = _q.isEmpty
        ? rows
        : rows.where((r) => r.join(' ').toLowerCase().contains(_q.toLowerCase())).toList();

    return Scaffold(
      appBar: U.header(context, 'Exams & Reports'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE3E8F0)),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                  icon: Icon(Icons.search, size: 18, color: Color(0xFFA9B2C1)),
                  hintText: 'Search exams…',
                  hintStyle: TextStyle(color: Color(0xFFA9B2C1), fontSize: 13.5),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              U.empty(Icons.bar_chart_rounded, 'No Exams Yet',
                  'Exam schedules and results will appear here once published.')
            else
              ...list.map((r) => U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r[0],
                            style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: T.ink,
                                height: 1.35)),
                        const SizedBox(height: 6),
                        Text(r[1],
                            style: const TextStyle(fontSize: 11.5, color: T.dim)),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

/// A student takes a quiz here. The score is saved back into v2.marks so the
/// admin sees it and the student's Reports show it.
class QuizTakeScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  final Map<String, dynamic> quiz;
  const QuizTakeScreen({super.key, required this.student, required this.db, required this.quiz});
  @override
  State<QuizTakeScreen> createState() => _QuizTakeScreenState();
}

class _QuizTakeScreenState extends State<QuizTakeScreen> {
  final _ans = <int, String>{};
  bool _busy = false;
  int? _score;

  List get _qs => (widget.quiz['questions'] as List?) ?? [];

  Future<void> _submit() async {
    if (_ans.length < _qs.length) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please answer every question'),
          behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _busy = true);
    var correct = 0;
    for (var i = 0; i < _qs.length; i++) {
      final q = _qs[i] as Map;
      if ('${_ans[i] ?? ''}'.trim().toLowerCase() == '${q['a'] ?? ''}'.trim().toLowerCase()) {
        correct++;
      }
    }
    final sid = '${widget.student['id']}';
    final total = _qs.length;
    final ok = await Store.update('content', (d) {
      final v2 = Map<String, dynamic>.from((d['v2'] as Map?) ?? {});
      final marks = List<dynamic>.from((v2['marks'] as List?) ?? []);
      marks.add({
        'sid': sid,
        'test': '${widget.quiz['title']}',
        'subj': 'Quiz',
        'score': correct,
        'max': total,
        'date': DateTime.now().toIso8601String().substring(0, 10),
      });
      v2['marks'] = marks;
      d['v2'] = v2;
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _score = correct;
    });
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save your score. Please try again.'),
          behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, '${widget.quiz['title'] ?? 'Quiz'}'),
        backgroundColor: T.canvas,
        body: _score != null
            ? Center(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('$_score / ${_qs.length}',
                    style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: T.navy)),
                const SizedBox(height: 8),
                const Text('Your score is saved', style: TextStyle(fontSize: 14, color: T.dim)),
                const SizedBox(height: 24),
                ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: LiveTheme.primary.value, foregroundColor: Colors.white),
                    child: const Text('Done')),
              ]))
            : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
                ...List.generate(_qs.length, (i) {
                  final q = _qs[i] as Map;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: T.card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Q${i + 1}. ${q['q']}',
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                      const SizedBox(height: 10),
                      TextField(
                        onChanged: (v) => _ans[i] = v,
                        decoration: const InputDecoration(
                            labelText: 'Your answer', border: OutlineInputBorder()),
                      ),
                    ]),
                  );
                }),
                const SizedBox(height: 8),
                SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                        onPressed: _busy ? null : _submit,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: LiveTheme.primary.value,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: Text(_busy ? 'Saving…' : 'Submit answers'))),
              ]),
      );
}

/// The quizzes this student's class can take.
class QuizListScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const QuizListScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final cls = '${student['cls'] ?? ''}';
    final all = (db['quizzes'] as List?) ?? [];
    final mine = all.whereType<Map>().where((q) {
      final c = '${q['cls'] ?? ''}';
      return c.isEmpty || c.toLowerCase() == 'all' || c == cls;
    }).toList();
    return Scaffold(
      appBar: U.header(context, 'Quiz / Online Test'),
      backgroundColor: T.canvas,
      body: mine.isEmpty
          ? U.empty(Icons.quiz_rounded, 'No Quizzes',
              'When a teacher creates a quiz for your class it appears here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              U.section('AVAILABLE FOR ${cls.toUpperCase()}'),
              ...mine.map((q) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: T.card,
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${q['title']}',
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w700, color: T.ink)),
                          Text('${(q['questions'] as List?)?.length ?? 0} questions',
                              style: const TextStyle(fontSize: 11, color: T.dim)),
                        ]),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.push(context,
                            MaterialPageRoute(
                                builder: (_) => QuizTakeScreen(
                                    student: student,
                                    db: db,
                                    quiz: Map<String, dynamic>.from(q)))),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: LiveTheme.primary.value,
                            foregroundColor: Colors.white),
                        child: const Text('Start'),
                      ),
                    ]),
                  )),
            ]),
    );
  }
}
