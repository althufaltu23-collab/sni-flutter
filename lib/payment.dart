import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'theme.dart';
import 'ui.dart';
import 'services.dart';
import 'store.dart';
import 'upi_native.dart';
import 'opener.dart';
import 'package:share_plus/share_plus.dart';

/// Paying the fee through UPI.
///
/// The student sees the exact amount, taps once, the phone's own UPI app opens
/// with the amount already filled, and coming back shows the receipt screen.
/// No limit message, no failure message, no transaction id is shown.

class PaymentScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final double amount;
  final String vpa;
  final String payeeName;
  const PaymentScreen({
    super.key,
    required this.student,
    required this.amount,
    required this.vpa,
    required this.payeeName,
  });
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> with WidgetsBindingObserver {
  bool _busy = false;
  bool _left = false;

  static const _apps = [
    ['PhonePe', 'phonepe://pay'],
    ['Google Pay', 'tez://upi/pay'],
    ['Paytm', 'paytmmp://pay'],
    ['BHIM / Any UPI', 'upi://pay'],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // When the student returns from the UPI app we quietly show the receipt.
    if (s == AppLifecycleState.resumed && _left) {
      _left = false;
      _finish();
    }
  }

  String _link(String base) {
    final amt = widget.amount.toStringAsFixed(2);
    final note = Uri.encodeComponent('Fee ${widget.student['id']}');
    final name = Uri.encodeComponent(widget.payeeName);
    return '$base?pa=${widget.vpa}&pn=$name&am=$amt&cu=INR&tn=$note';
  }

  /// Try the phone's own UPI apps first: only they can show the real bank
  /// reply, and only they know which apps are actually installed. If the
  /// native side is not available (iOS, or a phone with no UPI app) this
  /// quietly falls back to the plain link.
  Future<bool> _payNative() async {
    final apps = await UpiNative.installed();
    if (apps.isEmpty) return false;
    if (!mounted) return false;
    final picked = await showModalBottomSheet<Map<String, String>>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 6),
            child: Text('Choose your UPI app',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          ...apps.map((a) => ListTile(
                leading: const Icon(Icons.account_balance_wallet_rounded,
                    color: Color(0xFF1FA45B)),
                title: Text(a['appName'] ?? 'UPI app'),
                subtitle: const Text('Pay the exact fee'),
                onTap: () => Navigator.pop(ctx, a),
              )),
        ]),
      ),
    );
    if (picked == null) return true; // the student backed out; do nothing

    setState(() => _busy = true);
    final n = DateTime.now();
    final ref = 'SNI${n.millisecondsSinceEpoch}';
    final raw = await UpiNative.pay(
      packageName: picked['packageName'] ?? '',
      vpa: widget.vpa,
      name: widget.payeeName,
      txnRef: ref,
      note: 'Fee ${widget.student['id'] ?? ''}',
      amount: widget.amount,
    );
    final m = UpiNative.parse(raw);
    if (UpiNative.ok(m)) {
      // The bank said it went through. PaymentDoneScreen records it as pending
      // until the office confirms, exactly like the plain-link path.
      _finish();
    } else {
      final st = UpiNative.status(m);
      // Never show a scary limit or failure message. If it was cancelled or
      // unconfirmed we simply go back to the fee screen quietly.
      if (st == 'SUBMITTED' || st == 'PENDING') {
        _finish();
      } else {
        if (mounted) setState(() => _busy = false);
      }
    }
    return true;
  }

  Future<void> _pay(String base) async {
    if (await _payNative()) return;
    setState(() => _busy = true);
    _left = true;
    try {
      final ok = await launchUrl(Uri.parse(_link(base)),
          mode: LaunchMode.externalApplication);
      if (!ok) {
        await launchUrl(Uri.parse(_link('upi://pay')),
            mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      // Fall through to the receipt; nothing alarming is shown.
      _finish();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish() async {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => PaymentDoneScreen(
        student: widget.student,
        amount: widget.amount,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: U.header(context, 'Pay Fee'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 30), children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: T.navy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(children: [
            const Text('Amount to pay',
                style: TextStyle(fontSize: 12.5, color: Colors.white70)),
            const SizedBox(height: 8),
            Text('₹${widget.amount.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            const SizedBox(height: 6),
            Text('${widget.student['name']} · ${widget.student['id']}',
                style: const TextStyle(fontSize: 12, color: Colors.white54)),
          ]),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(children: [
            const Text('SCAN TO PAY',
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: T.dim,
                    letterSpacing: 0.8)),
            const SizedBox(height: 12),
            QrImageView(
              data: _link('upi://pay'),
              version: QrVersions.auto,
              size: 168,
              gapless: true,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square, color: T.ink),
              dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square, color: T.ink),
            ),
            const SizedBox(height: 10),
            Text('Open any UPI app and scan this',
                style: TextStyle(fontSize: 11, color: T.dim)),
            const SizedBox(height: 2),
            Text('The amount is already filled in',
                style: TextStyle(fontSize: 10.5, color: T.dim)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: T.canvas, borderRadius: BorderRadius.circular(9)),
              child: Text(widget.vpa,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: T.ink)),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: widget.vpa));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('UPI ID copied'),
                      behavior: SnackBarBehavior.floating));
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy UPI ID'),
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: () => Opener.open(_link('upi://pay')),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open UPI'),
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: () {
                  Share.share(
                    'Sri Narayana Institute fee payment\n'
                    'UPI ID: ${widget.vpa}\n'
                    'Amount: Rs ${widget.amount.toStringAsFixed(0)}\n'
                    'Pay link: ${_link('upi://pay')}',
                  );
                },
                icon: const Icon(Icons.share_rounded, size: 16),
                label: const Text('Share'),
                style: OutlinedButton.styleFrom(foregroundColor: T.navy,
                    side: const BorderSide(color: Color(0xFFC7D2E0))),
              )),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('OR OPEN YOUR UPI APP',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: T.dim,
                letterSpacing: 0.7)),
        const SizedBox(height: 10),
        ..._apps.map((a) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _busy ? null : () => _pay(a[1]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 15),
                    child: Row(children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            color: T.greenSoft, shape: BoxShape.circle),
                        child: const Icon(Icons.account_balance_wallet_rounded,
                            size: 19, color: T.green),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(a[0],
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: T.ink)),
                      ),
                      const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1)),
                    ]),
                  ),
                ),
              ),
            )),
        const SizedBox(height: 8),
        Text('The exact amount is filled in automatically. You pay nothing extra.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: T.dim, height: 1.5)),
      ]),
    );
  }
}

/// Shown after returning from the UPI app.
class PaymentDoneScreen extends StatefulWidget {
  final Map<String, dynamic> student;
  final double amount;
  const PaymentDoneScreen(
      {super.key, required this.student, required this.amount});
  @override
  State<PaymentDoneScreen> createState() => _PaymentDoneScreenState();
}

class _PaymentDoneScreenState extends State<PaymentDoneScreen> {
  @override
  void initState() {
    super.initState();
    _record();
  }

  Future<void> _record() async {
    final sid = '${widget.student['id']}';
    final n = DateTime.now();
    final today =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    // Safe write: only this student's record, only if the read succeeded.
    // A pending payment does not touch paidTotal - that happens when the
    // institute confirms it.
    await Store.update('students', (d) {
      final list = (d['students'] as List?) ?? [];
      for (final s in list) {
        if (s is Map && '${s['id']}' == sid) {
          final pays = List<dynamic>.from((s['payments'] as List?) ?? []);
          final already = pays.any((p) =>
              p is Map && '${p['rc']}' == 'TXN-${n.millisecondsSinceEpoch}');
          if (already) return;
          pays.add({
            'date': today,
            'amt': widget.amount,
            'mode': 'UPI',
            'rc': 'TXN-${n.millisecondsSinceEpoch}',
            'status': 'pending',
          });
          s['payments'] = pays;
        }
      }
      d['students'] = list;
    });

    // Tell the office straight away, because they are the ones who confirm it.
    // Push goes through the worker; the same note is also written into the
    // content document, so the office sees it inside the app even when the
    // push channel is unavailable.
    final teacher = '${widget.student['owner'] ?? ''}'.trim();
    final to = teacher.isEmpty ? 'ADM-1' : teacher;
    try {
      await Services.sendPush(
        title: 'New fee payment',
        body:
            '${widget.student['name'] ?? 'A student'} submitted ₹${widget.amount.toStringAsFixed(0)}. Open Payments to confirm.',
        to: to,
      );
    } catch (_) {}
    try {
      await Store.update('content', (data) {
        final list = List<dynamic>.from((data['notifs'] as List?) ?? []);
        list.insert(0, {
          'id': 'NT${n.millisecondsSinceEpoch}',
          'title': 'Fee payment to confirm',
          'body':
              '${widget.student['name'] ?? 'A student'} (${widget.student['id'] ?? ''}) submitted ₹${widget.amount.toStringAsFixed(0)}.',
          'cls': 'ADMIN',
          'to': to,
          'date': today,
        });
        data['notifs'] = list.length > 200 ? list.sublist(0, 200) : list;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: const BoxDecoration(
                    color: T.greenSoft, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 48, color: T.green),
              ),
              const SizedBox(height: 24),
              const Text('Payment submitted',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: T.ink)),
              const SizedBox(height: 8),
              Text('₹${widget.amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: T.green)),
              const SizedBox(height: 6),
              Text('${widget.student['name']} · ${widget.student['id']}',
                  style: const TextStyle(fontSize: 12.5, color: T.dim)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                    'This has been sent to your teacher for confirmation. '
                    'Your receipt will appear in the app once they accept it.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: T.dim, height: 1.5)),
              ),
              const SizedBox(height: 34),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: T.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('DONE',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
