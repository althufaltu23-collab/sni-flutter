import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'theme.dart';
import 'ui.dart';

/// A real admit card, not a profile page.
///
/// The student tile used to open the profile screen, which is not what a
/// parent needs the morning of an exam. This is laid out like an actual hall
/// ticket: institute header, photo, roll and class, the exam it is for, the
/// instructions, and a QR code the invigilator can scan to pull the record up.
class AdmitCardScreen extends StatelessWidget {
  final Map<String, dynamic> db;
  final Map<String, dynamic> student;
  const AdmitCardScreen({super.key, required this.db, required this.student});

  String get _name => '${student['name'] ?? ''}';
  String get _cls => '${student['cls'] ?? ''}';
  String get _roll => '${student['roll'] ?? ''}';
  String get _id => '${student['id'] ?? ''}';
  String get _photo => '${student['photo'] ?? ''}';
  String get _father => '${student['father'] ?? ''}';

  String get _exam {
    final exams = ((db['v2'] as Map?) ?? {})['exams'] as List? ?? [];
    for (final e in exams) {
      if (e is Map && '${e['cls'] ?? 'all'}' == _cls) {
        return '${e['title'] ?? e['name'] ?? 'Examination'}';
      }
    }
    return 'Examination';
  }

  String get _session {
    final inst = (db['institute'] as Map?) ?? {};
    return '${inst['session'] ?? '2026-2027'}';
  }

  @override
  Widget build(BuildContext context) {
    final qr = _id.isEmpty ? 'SNI' : 'SNI|$_id|$_cls';
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, 'Admit Card'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: T.line2, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(0.07),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              // header band
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: const BoxDecoration(
                  color: T.navy,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Image.asset('assets/logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.school_rounded,
                                  size: 20,
                                  color: T.navy)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sri Narayana Institute',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('ADMIT CARD',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10.5,
                                  letterSpacing: 2,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    Text('Session $_session',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 10.5)),
                  ],
                ),
              ),

              // body
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 86,
                          height: 104,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF0F7),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: T.line2),
                          ),
                          child: _photo.isEmpty
                              ? const Icon(Icons.person_rounded,
                                  size: 42, color: T.navy)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: Image.network(_photo,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                          Icons.person_rounded,
                                          size: 42,
                                          color: T.navy)),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _row('Name', _name),
                              _row('Class', _cls),
                              _row('Roll No', _roll),
                              _row('Student ID', _id),
                              if (_father.isNotEmpty) _row('Father', _father),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Examination',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: T.dim,
                                  letterSpacing: 0.6)),
                          const SizedBox(height: 3),
                          Text(_exam,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: T.ink)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text('Instructions',
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.dim,
                                      letterSpacing: 0.6)),
                              SizedBox(height: 6),
                              Text(
                                  '1. Carry this card to the examination hall.\n'
                                  '2. Reach the centre 15 minutes early.\n'
                                  '3. Mobile phones are not allowed inside.\n'
                                  '4. Write your roll number on every answer sheet.',
                                  style: TextStyle(
                                      fontSize: 11, height: 1.65, color: Color(0xFF475569))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          children: [
                            QrImageView(
                              data: qr,
                              version: QrVersions.auto,
                              size: 78,
                              gapless: true,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                  eyeShape: QrEyeShape.square, color: T.navy),
                              dataModuleStyle: const QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: T.navy),
                            ),
                            const SizedBox(height: 4),
                            const Text('Scan to verify',
                                style: TextStyle(fontSize: 8.5, color: T.dim)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('Principal',
                            style: TextStyle(fontSize: 10.5, color: T.dim)),
                        Text('Institute seal',
                            style: TextStyle(fontSize: 10.5, color: T.dim)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 74,
              child: Text(k,
                  style: const TextStyle(fontSize: 10.5, color: T.dim)),
            ),
            Expanded(
              child: Text(v.isEmpty ? '-' : v,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: T.ink)),
            ),
          ],
        ),
      );
}
