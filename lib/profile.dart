import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:barcode/barcode.dart';
import 'theme.dart';
import 'ui.dart';
import 'upload.dart';
import 'services.dart';

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final Map<String, dynamic> db;
  const ProfileScreen({super.key, required this.student, required this.db});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _newPhoto;

  Map<String, dynamic> get student => widget.student;
  Map<String, dynamic> get db => widget.db;

  String g(String k) => '${student[k] ?? ''}';

  Future<void> _changePhoto() async {
    final url = await Upload.photo();
    if (url == null) return;
    setState(() => _newPhoto = url);
    // Save only this student's photo, never the whole list.
    await Services.updateStudentPhoto(
      studentId: '${student['id'] ?? ''}',
      photoUrl: url,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Photo uploaded: $url'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _newPhoto ?? g('photo');
    final name = g('name').toUpperCase();
    final ini = name.trim().isEmpty
        ? '•'
        : name.trim().split(RegExp(r'\s+')).take(2).map((x) => x[0]).join().toUpperCase();

    return Scaffold(
      appBar: U.header(context, 'Student Profile'),
      backgroundColor: T.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          children: [
            U.card(
              pad: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
              child: Column(
                children: [
                  // Institute logo at the head of the ID card, framed the same
                  // way as the login page so the two match.
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFD4AF37), width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.asset('assets/logo.png',
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.school_rounded, size: 34, color: T.navy)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: _changePhoto,
                    child: Stack(
                      children: [
                  CircleAvatar(
                    radius: 52,
                    backgroundColor: const Color(0xFFE8EEF6),
                    backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                    child: photo.isEmpty
                        ? Text(ini,
                            style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: T.navy))
                        : null,
                  ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: T.navy,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(Icons.camera_alt_rounded,
                                size: 15, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 5),
                  Text('Class: ${g('cls')}',
                      style: const TextStyle(fontSize: 12.5, color: T.dim)),
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                    decoration: BoxDecoration(
                        color: T.green, borderRadius: BorderRadius.circular(7)),
                    child: const Text('ACTIVE',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.6)),
                  ),
                ],
              ),
            ),
            _box('Student Codes', [
              Row(
                children: [
                  Expanded(child: _qrBox('QR CODE', g('id'))),
                  const SizedBox(width: 14),
                  Expanded(child: _barBox('BARCODE', g('id'))),
                ],
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(g('id'),
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5)),
              ),
            ]),
            _box('Academic & Personal Details', [
              U.kv('Admission No', g('admissionNo').isEmpty ? g('id') : g('admissionNo')),
              U.kv('Roll Number', g('roll')),
              U.kv('Admission Date', niceDate(g('join'))),
              U.kv('Gender', g('gender')),
              U.kv('Date of Birth', niceDate(g('dob'))),
              U.kv('Nationality', g('nationality').isEmpty ? 'Indian' : g('nationality')),
              U.kv('Blood Group', g('blood')),
              U.kv('Category', g('category')),
              U.kv('Mother Tongue', g('motherTongue')),
            ]),
            _box('Family & Contact Details', [
              U.kv('Student Phone', g('phone')),
              U.kv('Student Email', g('email')),
              U.kv("Father's Name", g('father')),
              U.kv("Father's Phone", g('fatherPhone')),
              U.kv("Mother's Name", g('mother')),
              U.kv("Mother's Phone", g('motherPhone')),
              U.kv('Guardian Name', g('guardian')),
              U.kv('Guardian Phone', g('guardianPhone')),
            ]),
            _box('Address & Emergency', [
              U.kv('Emergency Contact', g('emergency')),
              U.kv('Current Address', g('address')),
              U.kv('Permanent Address', g('permAddress').isEmpty ? g('address') : g('permAddress')),
            ]),
            _box('Health & Medical Details', [
              U.kv('Height', g('height')),
              U.kv('Weight', g('weight')),
              U.kv('Medical History', g('medical')),
            ]),
            U.card(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                        color: T.blue, shape: BoxShape.circle),
                    child: const Icon(Icons.shield_outlined,
                        size: 16, color: T.blueIc),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Security & Password',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: T.ink)),
                        SizedBox(height: 2),
                        Text('Update your account password',
                            style: TextStyle(fontSize: 11, color: T.dim)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Color(0xFF98A2B3)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(String title, List<Widget> kids) => U.card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 10),
            ...kids,
          ],
        ),
      );

  Widget _frame(String label, Widget child) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(color: T.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF98A2B3),
                    letterSpacing: 0.8)),
            const SizedBox(height: 8),
            SizedBox(height: 62, child: Center(child: child)),
          ],
        ),
      );

  /// A real QR code that a scanner can read. It carries the student id.
  Widget _qrBox(String label, String data) => _frame(
        label,
        QrImageView(
          data: data.isEmpty ? 'SNI' : data,
          version: QrVersions.auto,
          size: 62,
          gapless: true,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square, color: T.ink),
          dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square, color: T.ink),
        ),
      );

  /// A real Code-128 barcode drawn from the same id.
  Widget _barBox(String label, String data) => _frame(
        label,
        CustomPaint(
          size: const Size(120, 62),
          painter: _BarPainter(data.isEmpty ? 'SNI' : data),
        ),
      );
}


/// Draws a real Code-128 barcode so a scanner reads the student id.
class _BarPainter extends CustomPainter {
  final String data;
  _BarPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final bc = Barcode.code128();
    final paint = Paint()..color = T.ink;
    for (final el in bc.make(data, width: size.width, height: size.height)) {
      if (el is BarcodeBar && el.black) {
        canvas.drawRect(
            Rect.fromLTWH(el.left, el.top, el.width, el.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.data != data;
}
