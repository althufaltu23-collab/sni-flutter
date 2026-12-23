import 'package:flutter/material.dart';
import 'api.dart';
import 'store.dart';
import 'services.dart';
import 'notify.dart';
import 'theme.dart';
import 'ui.dart';

/// Suggestion & Complaint Box — the one screen in this app that the reference
/// design has no equivalent for.
///
/// A parent or student writes a note to the office. They can leave their name
/// or send it anonymously, and they only ever see their own notes. The office
/// sees every note for the classes it handles, can mark one as read, reply to
/// it, or delete it. Everything lives in the same `content` document the rest
/// of the app uses, under the `suggestions` key.
class SuggestionBoxScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final Map<String, dynamic>? student; // null => admin / office view
  final bool canModerate;
  const SuggestionBoxScreen({
    super.key,
    required this.db,
    this.student,
    this.canModerate = false,
  });

  @override
  State<SuggestionBoxScreen> createState() => _SuggestionBoxScreenState();
}

class _SuggestionBoxScreenState extends State<SuggestionBoxScreen> {
  late Map<String, dynamic> _db = widget.db;
  final _text = TextEditingController();
  final _name = TextEditingController();
  bool _anon = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.text = '${widget.student?['name'] ?? ''}';
    _anon = widget.student == null;
    _reload();
  }

  @override
  void dispose() {
    _text.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final fresh = await Api.loadAll();
    if (!mounted) return;
    setState(() => _db = fresh);
  }

  List<Map> get _all {
    final raw = (_db['suggestions'] as List?) ?? [];
    return raw.whereType<Map>().toList();
  }

  /// A student sees only their own notes. The office sees everything for the
  /// classes it runs.
  List<Map> get _visible {
    if (widget.canModerate) return _all;
    final id = '${widget.student?['id'] ?? ''}';
    return _all.where((m) => '${m['sid'] ?? ''}' == id).toList();
  }

  String get _today {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Future<void> _send() async {
    final msg = _text.text.trim();
    if (msg.isEmpty) {
      _msg('Please write something first');
      return;
    }
    setState(() => _busy = true);
    final ok = await Store.update('content', (data) {
      final list = List<dynamic>.from((data['suggestions'] as List?) ?? []);
      list.insert(0, {
        'id': 'SUG${DateTime.now().millisecondsSinceEpoch}',
        'sid': '${widget.student?['id'] ?? ''}',
        'name': _anon ? 'Anonymous' : _name.text.trim(),
        'cls': '${widget.student?['cls'] ?? ''}',
        'text': msg,
        'date': _today,
        'at': DateTime.now().toIso8601String(),
        'status': 'new',
        'reply': '',
      });
      data['suggestions'] = list;
    });
    // Tell the office straight away, the same way a doubt or a fee payment
    // already does, so nothing a student sends lands silently.
    if (ok) {
      try {
        final owner = '${widget.student?['owner'] ?? ''}'.trim();
        await Services.sendPush(
          title: 'New suggestion from ${_anon ? 'a student' : (widget.student?['name'] ?? 'a student')}',
          body: msg.length > 90 ? msg.substring(0, 90) : msg,
          to: owner.isEmpty ? 'ADMIN' : owner,
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      _msg('Could not send. Please try again.');
      return;
    }
    _text.clear();
    await _reload();
    if (!mounted) return;
    // Tell the office straight away instead of waiting for them to open
    // the screen and notice something new.
    // Only the teacher who owns this student is told, never the other one.
    final owner = '${widget.student?['owner'] ?? ''}'.trim();
    final target = owner.isEmpty ? 'ADM-1' : owner;
    Notify.cls(target, 'New suggestion from ${_anon ? 'a parent' : _name.text.trim()}',
        msg.length > 90 ? msg.substring(0, 90) : msg);
    _msg('Sent to the office');
  }

  Future<void> _mark(Map m, String status) async {
    final ok = await Store.update('content', (data) {
      final list = List<dynamic>.from((data['suggestions'] as List?) ?? []);
      for (final x in list) {
        if (x is Map && '${x['id']}' == '${m['id']}') x['status'] = status;
      }
      data['suggestions'] = list;
    });
    if (!mounted) return;
    if (!ok) _msg('Could not update');
    await _reload();
  }

  Future<void> _reply(Map m) async {
    final c = TextEditingController(text: '${m['reply'] ?? ''}');
    final txt = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reply to the parent'),
        content: TextField(
          controller: c,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Write your reply'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, c.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (txt == null || txt.isEmpty) return;
    final ok = await Store.update('content', (data) {
      final list = List<dynamic>.from((data['suggestions'] as List?) ?? []);
      for (final x in list) {
        if (x is Map && '${x['id']}' == '${m['id']}') {
          x['reply'] = txt;
          x['status'] = 'answered';
        }
      }
      data['suggestions'] = list;
    });
    if (!mounted) return;
    if (!ok) _msg('Could not save the reply');
    await _reload();
  }

  Future<void> _delete(Map m) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('It will be removed for everyone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    final ok = await Store.update('content', (data) {
      final list = List<dynamic>.from((data['suggestions'] as List?) ?? []);
      list.removeWhere((x) => x is Map && '${x['id']}' == '${m['id']}');
      data['suggestions'] = list;
    });
    if (!mounted) return;
    if (!ok) _msg('Could not delete');
    await _reload();
  }

  void _msg(String m) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'answered':
        return const Color(0xFF15803D);
      case 'read':
        return const Color(0xFFB45309);
      default:
        return T.navy;
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, widget.canModerate ? 'Suggestion Box' : 'Suggestion Box'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            U.card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Write to the office',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: T.ink)),
                  const SizedBox(height: 6),
                  const Text(
                      'A suggestion, a complaint, or anything the office should know. '
                      'Your note goes straight to the institute office.',
                      style: TextStyle(fontSize: 12.5, color: T.dim, height: 1.5)),
                  const SizedBox(height: 14),
                  if (widget.student != null)
                    Row(
                      children: [
                        Checkbox(
                          value: _anon,
                          onChanged: (v) => setState(() => _anon = v ?? false),
                        ),
                        const Expanded(
                            child: Text('Send without my name',
                                style: TextStyle(fontSize: 13))),
                      ],
                    ),
                  if (widget.student != null && !_anon)
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Your name'),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _text,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Type your message here',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _send,
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: Text(_busy ? 'Sending...' : 'Send to the office'),
                      style: FilledButton.styleFrom(
                          backgroundColor: T.navy, foregroundColor: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.canModerate ? 'Received notes' : 'Your notes',
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: T.ink)),
            const SizedBox(height: 10),
            if (list.isEmpty)
              U.empty(Icons.mark_email_unread_rounded, 'No notes yet',
                  widget.canModerate
                      ? 'Notes sent by parents and students will appear here.'
                      : 'Anything you send to the office will appear here.')
            else
              ...list.map((m) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: U.card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('${m['name'] ?? 'Anonymous'}',
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: T.ink)),
                              ),
                              Builder(builder: (_) {
                                final st = '${m['status'] ?? 'new'}';
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: _statusColor(st).withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(st,
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: _statusColor(st))),
                                );
                              }),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('${m['cls'] ?? ''}  ·  ${m['date'] ?? ''}',
                              style: const TextStyle(fontSize: 11, color: T.dim)),
                          const SizedBox(height: 8),
                          Text('${m['text'] ?? ''}',
                              style: const TextStyle(fontSize: 13, height: 1.5)),
                          if (('${m['reply'] ?? ''}').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Office reply',
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: T.dim)),
                                  const SizedBox(height: 4),
                                  Text('${m['reply']}',
                                      style: const TextStyle(fontSize: 12.5, height: 1.45)),
                                ],
                              ),
                            ),
                          ],
                          if (widget.canModerate) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _mark(m, 'read'),
                                  icon: const Icon(Icons.done_rounded, size: 16),
                                  label: const Text('Mark read'),
                                ),
                                TextButton.icon(
                                  onPressed: () => _reply(m),
                                  icon: const Icon(Icons.reply_rounded, size: 16),
                                  label: const Text('Reply'),
                                ),
                                TextButton.icon(
                                  onPressed: () => _delete(m),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                  label: const Text('Delete'),
                                  style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFB91C1C)),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}
