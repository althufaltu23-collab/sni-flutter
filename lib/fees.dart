import 'package:flutter/material.dart';
import 'theme.dart';
import 'fee_calc.dart';
import 'payment.dart';
import 'ui.dart';

class FeesScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const FeesScreen({super.key, required this.student, required this.db});

  double get _mfee => (student['mfee'] is num) ? (student['mfee'] as num).toDouble() : 1200;
  double get _paid => (student['paidTotal'] is num) ? (student['paidTotal'] as num).toDouble() : 0;
  List get _heads {
    final v2 = (db['v2'] as Map?) ?? {};
    return (v2['feeHeads'] as List?) ?? [];
  }

  /// True when the institute has not yet supplied its real UPI id.
  bool get _upiNotReady {
    final u = '${db['upi'] ?? ''}'.trim().toLowerCase();
    return u.isEmpty || u == 'srinarayana@upi';
  }


  /// Every month from joining up to now, each marked paid or still due.
  /// A student can see exactly which month is cleared and which is not.

  /// The UPI id this student should pay to: their own teacher's, and the
  /// institute one only when that teacher has not set anything.
  String _upiForStudent() {
    final inst = (db['institute'] as Map?) ?? {};
    final fallback = '${inst['upi'] ?? ''}'.trim();
    final owner = '${student['owner'] ?? ''}'.trim();
    if (owner.isNotEmpty) {
      for (final t in ((db['teachers'] as List?) ?? [])) {
        if (t is Map && '${t['id']}' == owner) {
          final mine = '${t['upi'] ?? ''}'.trim();
          if (mine.isNotEmpty) return mine;
        }
      }
    }
    return fallback;
  }

  List<Map<String, dynamic>> get _months {
    final join = DateTime.tryParse('${student['join'] ?? ''}');
    if (join == null) return [];
    final mfee = (student['mfee'] as num?)?.toDouble() ?? 0;
    if (mfee <= 0) return [];
    final paid = FeeCalc.paid(student);
    final now = DateTime.now();
    final rows = <Map<String, dynamic>>[];
    var covered = paid;
    // Billing starts at the session start, so a student who joined earlier
    // must not see the months before it as dues. That is what made the screen
    // say "Total Due Rs 0" and list three months at Rs 1200 each at the same
    // time.
    var start = DateTime(join.year, join.month);
    final ss = FeeCalc.sessionStart;
    if (start.isBefore(DateTime(ss.year, ss.month))) {
      start = DateTime(ss.year, ss.month);
    }
    var m = start;
    while (!m.isAfter(DateTime(now.year, now.month))) {
      final need = mfee;
      final cleared = covered >= need - 0.01;
      if (cleared) covered -= need;
      rows.add({
        'label': _monthName(m.month) + ' ' + m.year.toString(),
        'paid': cleared,
        'amt': need,
      });
      m = DateTime(m.year, m.month + 1);
    }
    return rows.reversed.toList();
  }

  static String _monthName(int m) => const [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'
      ][m - 1];

  @override
  Widget build(BuildContext context) {
    // One calculation for the whole app. The old version billed a single
    // month (mfee) while the month-by-month list billed every month since
    // joining, so this screen could say "nothing pending" while the list below
    // it showed three months due.
    final paid = FeeCalc.paid(student);
    final total = FeeCalc.billed(student);
    final due = FeeCalc.due(student);
    final pct = total > 0 ? ((paid / total) * 100).clamp(0, 100).round() : 0;

    return Scaffold(
      appBar: U.header(context, 'Fees'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Due',
                      style: TextStyle(fontSize: 13, color: T.dim, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(money(due),
                            style: const TextStyle(
                                fontSize: 29,
                                fontWeight: FontWeight.w800,
                                color: T.red,
                                letterSpacing: -0.5)),
                      ),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                            color: T.redSoft, shape: BoxShape.circle),
                        child: const Icon(Icons.credit_card_rounded,
                            color: T.red, size: 24),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct / 100,
                      minHeight: 9,
                      backgroundColor: T.line,
                      valueColor: const AlwaysStoppedAnimation(T.green),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text('$pct% paid',
                      style: const TextStyle(fontSize: 12, color: T.dim)),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: T.line),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Fee',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF98A2B3))),
                            const SizedBox(height: 4),
                            Text(money(total),
                                style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Paid',
                                style: TextStyle(fontSize: 11.5, color: Color(0xFF98A2B3))),
                            const SizedBox(height: 4),
                            Text(money(paid),
                                style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: T.green)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_months.isNotEmpty) ...[
              U.section('Month by month'),
              Container(
                decoration: T.card,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(children: _months.map((m) {
                  final done = m['paid'] == true;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      Icon(done ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                          size: 18, color: done ? T.green : T.red),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${m['label']}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600, color: T.ink)),
                      ),
                      Text('₹${(m['amt'] as double).toStringAsFixed(0)}',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: done ? T.green : T.red)),
                      const SizedBox(width: 8),
                      Text(done ? 'Paid' : 'Due',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: done ? T.green : T.red)),
                    ]),
                  );
                }).toList()),
              ),
            ],
            if (_heads.isNotEmpty) ...[
              U.section('Fee heads'),
              ..._heads.map((h) {
                final m = Map<String, dynamic>.from(h as Map);
                final amt = (m['amt'] is num) ? (m['amt'] as num).toDouble() : 0.0;
                final disc = (m['disc'] is num) ? (m['disc'] as num).toDouble() : 0.0;
                final fine = (m['fine'] is num) ? (m['fine'] as num).toDouble() : 0.0;
                final pd = (m['paid'] is num) ? (m['paid'] as num).toDouble() : 0.0;
                final du = (amt - disc + fine - pd);
                final ok = du <= 0;
                return U.card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${m['name'] ?? 'Fee'}',
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: ok ? T.greenSoft : T.redSoft,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(ok ? 'PAID' : '${money0(du)} DUE',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: ok ? T.green : T.red)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Table(
                        columnWidths: const {
                          0: FlexColumnWidth(2.2),
                          1: FlexColumnWidth(1),
                          2: FlexColumnWidth(1),
                          3: FlexColumnWidth(1),
                          4: FlexColumnWidth(1),
                          5: FlexColumnWidth(1),
                        },
                        children: [
                          const TableRow(children: [
                            Text('Fee Type', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                            Text('Amt', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                            Text('Disc', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                            Text('Fine', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                            Text('Paid', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                            Text('Due', textAlign: TextAlign.right, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF98A2B3))),
                          ]),
                          TableRow(children: [
                            Text('${m['name'] ?? ''}', style: const TextStyle(fontSize: 11, color: T.ink)),
                            Text(money0(amt), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: T.ink)),
                            Text(money0(disc), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: T.ink)),
                            Text(money0(fine), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: T.ink)),
                            Text(money0(pd), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: T.ink)),
                            Text(money0(du < 0 ? 0 : du), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: T.ink)),
                          ]),
                          TableRow(children: [
                            const Text('Total', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                            Text(money0(amt), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                            Text(money0(disc), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                            Text(money0(fine), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                            Text(money0(pd), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                            Text(money0(du < 0 ? 0 : du), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: T.ink)),
                          ]),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (due > 0)
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PaymentScreen(
                        student: student,
                        amount: due,
                        vpa: _upiForStudent(),
                        payeeName: '${((db['institute'] as Map?) ?? {})['name'] ?? 'Sri Narayana Institute'}',
                      ),
                    ));
                  },
                  icon: const Icon(Icons.credit_card_rounded, size: 19),
                  label: Text('Pay Fees — ${money0(due)}',
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            // Paid through a QR code or by typing the UPI ID instead? This is
            // the button that tells the office, so they can confirm it.
            if (due > 0) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Tell the office you paid?'),
                        content: Text(
                            'It will be sent to your teacher that you paid '
                            '${money0(due)}. They will confirm it and your '
                            'receipt will appear in the app.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel')),
                          FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Send')),
                        ],
                      ),
                    );
                    if (yes != true || !context.mounted) return;
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PaymentDoneScreen(
                          student: student, amount: due),
                    ));
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 19),
                  label: Text('I have paid — tell the office',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: T.navy,
                    side: BorderSide(color: T.navy.withOpacity(0.35), width: 1.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ]
            else
              U.card(
                child: const Center(
                  child: Text('✓ Fees clear — nothing pending',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: T.green)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
