import 'package:flutter/material.dart';
import 'theme.dart';
import 'receipt_pdf.dart';
import 'ui.dart';

class ReceiptScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ReceiptScreen({super.key, required this.student, required this.db});

  @override
  Widget build(BuildContext context) {
    final pays = ((student['payments'] as List?) ?? []).reversed.toList();
    final inst = (db['institute'] as Map?) ?? {};
    final instName = '${inst['name'] ?? 'Sri Narayana Institute'}';
    final instAddr = '${inst['address'] ?? ''}';

    return Scaffold(
      appBar: U.header(context, 'Fee Receipt'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: pays.isEmpty
            ? U.empty(Icons.receipt_long_rounded, 'No Receipt Yet',
                'Once a payment is recorded, the receipt will appear here.')
            : Column(
                children: [
                  // Save the newest receipt as a real PDF the parent can keep.
                  if (pays.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final pay = Map<String, dynamic>.from(pays.first as Map);
                            final bytes = await ReceiptPdf.build(
                              student: student,
                              payment: pay,
                              instituteName: instName,
                              upi: '${inst['upi'] ?? ''}',
                            );
                            await ReceiptPdf.saveAndShare(
                                bytes, 'Receipt-${pay['rc'] ?? 'fee'}.pdf');
                          },
                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                          label: const Text('Download receipt as PDF'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: T.navy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13)),
                        ),
                      ),
                    ),
                  for (var i = 0; i < pays.length && i < 3; i++) ...[
                    _copy('OFFICE COPY', pays[i], instName, instAddr, i),
                    _copy('STUDENT COPY', pays[i], instName, instAddr, i),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _copy(String tag, dynamic p, String instName, String instAddr, int idx) {
    final m = (p is Map) ? Map<String, dynamic>.from(p) : <String, dynamic>{};
    final amt = (m['amt'] is num) ? (m['amt'] as num).toDouble() : 0.0;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7ECF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                    color: T.navy, borderRadius: BorderRadius.circular(5)),
                child: Text(tag,
                    style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.8)),
              ),
              Text('${m['rc'] ?? 'RCP-${idx + 1}'}',
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: T.dim)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                    color: Color(0xFFF4F6F9), shape: BoxShape.circle),
                child: const Icon(Icons.school_rounded, color: T.navy, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(instName,
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: T.ink)),
                    if (instAddr.isNotEmpty)
                      Text(instAddr,
                          style: const TextStyle(fontSize: 10, color: T.dim)),
                  ],
                ),
              ),
              const Icon(Icons.qr_code_2_rounded, size: 48, color: T.ink),
            ],
          ),
          const Divider(height: 20, color: T.line),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Student: ${student['name'] ?? ''}',
                  style: const TextStyle(fontSize: 11, color: T.ink)),
              Text('ID: ${student['id'] ?? ''}',
                  style: const TextStyle(fontSize: 11, color: T.ink)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Class: ${student['cls'] ?? ''}',
                  style: const TextStyle(fontSize: 11, color: T.ink)),
              Text('Date: ${niceDate(m['date'])}',
                  style: const TextStyle(fontSize: 11, color: T.ink)),
            ],
          ),
          const SizedBox(height: 12),
          Table(
            border: const TableBorder(
              horizontalInside: BorderSide(color: Color(0xFFF4F6F9)),
            ),
            children: [
              const TableRow(children: [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('PARTICULARS',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF8A94A6))),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('AMOUNT',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF8A94A6))),
                ),
              ]),
              TableRow(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Text('Fee payment (${m['mode'] ?? 'Cash'})',
                      style: const TextStyle(fontSize: 11.5, color: T.ink)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Text(money(amt),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: T.ink)),
                ),
              ]),
              TableRow(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Text('Total Received',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: T.ink)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Text(money(amt),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: T.ink)),
                ),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          Text('Total Received: ${money(amt)} (INR ${amt.toStringAsFixed(0)} Only)',
              style: const TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF64748B),
                  height: 1.45)),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(width: 130, height: 1, color: const Color(0xFF94A3B8)),
                const SizedBox(height: 5),
                Text('Authorised Signatory\nFor $instName',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
