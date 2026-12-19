import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';
import 'ui.dart';
import 'theme_live.dart';
import 'fee_calc.dart';

/// Fees Due — one screen the office uses every month.
///
/// It lists only the students who actually owe money, with the parent's
/// number and the exact amount, and lets the office send a ready-written
/// reminder on WhatsApp or by SMS in English, Hindi or Bengali, one student
/// at a time or everyone at once.
class AdminFeesDueScreen extends StatefulWidget {
  final List<Map<String, dynamic>> students;
  const AdminFeesDueScreen({super.key, required this.students});
  @override
  State<AdminFeesDueScreen> createState() => _AdminFeesDueScreenState();
}

class _AdminFeesDueScreenState extends State<AdminFeesDueScreen> {
  String _lang = 'English';
  String _q = '';

  /// The three messages. Only the name and the amount change.
  static const _tpl = {
    'English':
        'Dear Parent, this is a gentle reminder from Sri Narayana Institute. '
            'The fee due for {name} is Rs {amt}. Kindly pay at the earliest. '
            'Thank you.',
    'Hindi':
        'प्रिय अभिभावक, श्री नारायण इंस्टिट्यूट की ओर से विनम्र सूचना। '
            '{name} की बकाया फीस ₹{amt} है। कृपया शीघ्र भुगतान करें। धन्यवाद।',
    'Bengali':
        'প্রিয় অভিভাবক, শ্রী নারায়ণ ইনস্টিটিউটের পক্ষ থেকে বিনীত অনুরোধ। '
            '{name}-এর বাকি ফি ₹{amt}। অনুগ্রহ করে শীঘ্রই পরিশোধ করুন। ধন্যবাদ।',
  };

  /// The chip must show the language in its own script, otherwise a Bengali
  /// parent taps what looks like "Bengali" in English letters and gets the
  /// wrong message.
  static String _label(String k) => switch (k) {
        'English' => 'English',
        'Hindi' => 'हिंदी',
        'Bengali' => 'বাংলা',
        _ => k,
      };

  String _msg(Map<String, dynamic> s) {
    final due = FeeCalc.payable(s);
    return _tpl[_lang]!
        .replaceAll('{name}', '${s['name'] ?? ''}')
        .replaceAll('{amt}', due.toStringAsFixed(0));
  }

  List<Map<String, dynamic>> get _due {
    final list = widget.students
        .where((s) => FeeCalc.due(s) > 0)
        .where((s) => _q.isEmpty ||
            '${s['name']}'.toLowerCase().contains(_q.toLowerCase()) ||
            '${s['id']}'.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    list.sort((a, b) => FeeCalc.due(b).compareTo(FeeCalc.due(a)));
    return list;
  }

  String _phone(Map<String, dynamic> s) {
    final raw = '${s['phone'] ?? s['fatherPhone'] ?? s['motherPhone'] ?? ''}'
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.isEmpty) return '';
    if (raw.length == 10) return '91$raw';
    return raw;
  }

  Future<void> _send(Map<String, dynamic> s, bool whatsapp) async {
    final phone = _phone(s);
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No phone number saved for ${s['name']}'),
          behavior: SnackBarBehavior.floating));
      return;
    }
    final text = Uri.encodeComponent(_msg(s));
    final uri = whatsapp
        ? Uri.parse('https://wa.me/$phone?text=$text')
        : Uri.parse('sms:$phone?body=$text');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open WhatsApp or Messages on this phone'),
          behavior: SnackBarBehavior.floating));
    }
  }

  /// Open WhatsApp for every student who owes money, one after another.
  Future<void> _sendAll() async {
    final list = _due.where((s) => _phone(s).isNotEmpty).toList();
    if (list.isEmpty) return;
    for (final s in list) {
      await _send(s, true);
      await Future.delayed(const Duration(milliseconds: 700));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _due;
    final total = list.fold<double>(0, (a, s) => a + FeeCalc.payable(s));
    return Scaffold(
      appBar: U.header(context, 'Fees Due'),
      backgroundColor: T.canvas,
      body: Column(children: [
        // language + total
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          color: LiveTheme.primary.value,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${list.length} students owe ₹${total.toStringAsFixed(0)}',
                style: const TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(children: [
              const Text('Message language',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(width: 10),
              ..._tpl.keys.map((k) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_label(k), style: const TextStyle(fontSize: 11.5)),
                      selected: _lang == k,
                      onSelected: (_) => setState(() => _lang = k),
                      selectedColor: Colors.white,
                      backgroundColor: Colors.white24,
                      labelStyle: TextStyle(
                          color: _lang == k ? LiveTheme.primary.value : Colors.white,
                          fontWeight: FontWeight.w700),
                    ),
                  )),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: 'Search a student',
                border: OutlineInputBorder(),
                isDense: true),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? U.empty(Icons.check_circle_rounded, 'Nothing Due',
                  'Every student has paid up to this month.')
              : ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 100), children: [
                  ...list.map((s) {
                    final due = FeeCalc.payable(s);
                    final phone = _phone(s);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: T.card,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${s['name']}',
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: T.ink)),
                                  Text(
                                      '${s['id']} · ${s['cls'] ?? ''} · ${phone.isEmpty ? 'no number' : phone}',
                                      style: const TextStyle(fontSize: 11, color: T.dim)),
                                ]),
                          ),
                          Text('₹${due.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: T.red)),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _send(s, true),
                              icon: const Icon(Icons.chat_rounded, size: 17),
                              label: const Text('WhatsApp'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF25D366),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 10)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _send(s, false),
                              icon: const Icon(Icons.sms_rounded, size: 17),
                              label: const Text('Message'),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: LiveTheme.primary.value,
                                  padding: const EdgeInsets.symmetric(vertical: 10)),
                            ),
                          ),
                        ]),
                      ]),
                    );
                  }),
                ]),
        ),
      ]),
      floatingActionButton: list.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _sendAll,
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.send_rounded),
              label: Text('Send all (${list.length})'),
            ),
    );
  }
}
