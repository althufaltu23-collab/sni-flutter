import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';
import 'fee_calc.dart';

/// Every payment the office has confirmed, newest first.
///
/// Before this the Receipts tile opened the Payments screen, which only lists
/// payments still waiting to be confirmed - so a confirmed receipt could never
/// be opened again. This reads the payments already on each student's record.
class AdminReceiptsScreen extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  const AdminReceiptsScreen({super.key, required this.students});

  @override
  Widget build(BuildContext context) {
    final rows = <Map<String, dynamic>>[];
    for (final s in students) {
      for (final p in ((s['payments'] as List?) ?? [])) {
        if (p is! Map) continue;
        final st = '${p['status'] ?? ''}'.toLowerCase();
        if (st == 'pending' || st == 'rejected') continue;
        rows.add({
          ...Map<String, dynamic>.from(p),
          '_name': '${s['name'] ?? ''}',
          '_id': '${s['id'] ?? ''}',
          '_cls': '${s['cls'] ?? ''}',
          '_paid': FeeCalc.paid(s),
          '_due': FeeCalc.due(s),
        });
      }
    }
    rows.sort((a, b) => '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}'));

    return Scaffold(
      appBar: U.header(context, 'Receipts'),
      backgroundColor: T.canvas,
      body: rows.isEmpty
          ? U.empty(Icons.receipt_long_rounded, 'No Receipts Yet',
              'Once a payment is confirmed, its receipt appears here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              Text('${rows.length} receipt${rows.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: T.dim)),
              const SizedBox(height: 10),
              ...rows.map((r) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: T.card,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text('${r['_name']}',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                            Text('₹${((r['amt'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)}',
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: T.green)),
                          ]),
                          const SizedBox(height: 4),
                          Text('${r['_id']} · ${r['_cls']}',
                              style: const TextStyle(fontSize: 11, color: T.dim)),
                          const SizedBox(height: 6),
                          Text('${r['rc'] ?? ''} · ${r['date'] ?? ''} · ${r['mode'] ?? 'Cash'}',
                              style: const TextStyle(fontSize: 11.5, color: T.dim)),
                          const SizedBox(height: 8),
                          Row(children: [
                            Text('Total paid ₹${(r['_paid'] as double).toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 11, color: T.green)),
                            const Spacer(),
                            Text('Due ₹${(r['_due'] as double).toStringAsFixed(0)}',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: (r['_due'] as double) > 0 ? T.red : T.dim)),
                          ]),
                        ]),
                  )),
            ]),
    );
  }
}
