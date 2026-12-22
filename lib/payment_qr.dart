// Lets each teacher put their own UPI id in, and shows the QR that the
// student will pay to. If a teacher has not set one, the main admin's id is
// used instead, so a student always has somewhere to pay.

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

class PaymentQrScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final Map<String, dynamic> teacher;
  const PaymentQrScreen({super.key, required this.db, required this.teacher});

  @override
  State<PaymentQrScreen> createState() => _PaymentQrScreenState();
}

class _PaymentQrScreenState extends State<PaymentQrScreen> {
  final _upi = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  bool _loaded = false;
  String _fallback = '';

  String get _id => '${widget.teacher['id'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _upi.dispose();
    _name.dispose();
    super.dispose();
  }

  void _load() {
    final list = (widget.db['teachers'] as List?) ?? [];
    for (final t in list) {
      if (t is Map && '${t['id']}' == _id) {
        _upi.text = '${t['upi'] ?? ''}';
        _name.text = '${t['upiName'] ?? t['name'] ?? ''}';
      }
    }
    final inst = (widget.db['institute'] as Map?) ?? {};
    _fallback = '${inst['upi'] ?? ''}'.trim();
    setState(() => _loaded = true);
  }

  /// What the student will actually pay to: this teacher's id, or the
  /// institute one when the teacher has not set anything.
  String get _effective {
    final mine = _upi.text.trim();
    return mine.isNotEmpty ? mine : _fallback;
  }

  String get _payee =>
      _name.text.trim().isEmpty ? 'Sri Narayana Institute' : _name.text.trim();

  String get _upiLink {
    final v = _effective;
    if (v.isEmpty) return '';
    return 'upi://pay?pa=${Uri.encodeComponent(v)}'
        '&pn=${Uri.encodeComponent(_payee)}'
        '&cu=INR';
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final mine = _upi.text.trim();
    final nm = _name.text.trim();
    final ok = await Store.update('institute', (d) {
      final list = List<dynamic>.from((d['teachers'] as List?) ?? []);
      for (var i = 0; i < list.length; i++) {
        final t = list[i];
        if (t is Map && '${t['id']}' == _id) {
          final copy = Map<String, dynamic>.from(t);
          copy['upi'] = mine;
          copy['upiName'] = nm;
          list[i] = copy;
        }
      }
      d['teachers'] = list;
      // The main admin's id doubles as the institute fallback.
      if (_id == 'ADM-1') d['upi'] = mine;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Saved. Your students will pay to this UPI id.'
            : 'Could not save - check the connection and try again'),
        behavior: SnackBarBehavior.floating));
    if (ok) {
      setState(() => _fallback = _effective);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, 'Payment QR'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        children: [
          U.card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Your UPI id',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: T.dim)),
              const SizedBox(height: 8),
              TextField(
                controller: _upi,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'UPI ID',
                  hintText: 'something@okaxis',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Name shown in the UPI app',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: _busy ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(_busy ? 'Saving...' : 'Save my UPI id',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          if (_loaded && _effective.isEmpty)
            U.card(
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                    'No UPI id is set yet. Until one is added, students cannot '
                    'pay from the app.',
                    style: TextStyle(fontSize: 12.5, color: T.dim, height: 1.5)),
              ),
            )
          else if (_loaded) ...[
            U.card(
              child: Column(children: [
                Text(
                    _upi.text.trim().isEmpty
                        ? 'Your students will pay to the institute UPI id'
                        : 'Your students will pay to your UPI id',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: T.dim)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE3E8F0))),
                  child: QrImageView(
                    data: _upiLink,
                    version: QrVersions.auto,
                    size: 190,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(_effective,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w800, color: T.ink)),
                const SizedBox(height: 4),
                Text(_payee,
                    style: const TextStyle(fontSize: 12, color: T.dim)),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
