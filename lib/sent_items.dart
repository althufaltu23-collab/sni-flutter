import 'package:flutter/material.dart';
import 'api.dart';
import 'store.dart';
import 'notify.dart';
import 'theme.dart';
import 'ui.dart';

/// Every collection the office publishes into, in one place.
///
/// Notices, homework and classwork were the start; the office also publishes
/// study material, gallery albums, events, surveys, PTM dates, quizzes,
/// holidays, announcements, videos, fee heads and extra dues. All of them are
/// listed here so anything sent by mistake can be edited or removed instead of
/// being stuck on the server with no way back.
class SentItemsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const SentItemsScreen({super.key, required this.db});

  @override
  State<SentItemsScreen> createState() => _SentItemsScreenState();
}

/// One publishable collection: where it lives, what to call it, and which
/// fields make a sensible title and subtitle.
class _Bucket {
  final String label;
  final String key;      // key inside content or content.v2
  final bool inV2;
  final String titleField;
  final String subField;
  const _Bucket(this.label, this.key, this.inV2, this.titleField, this.subField);
}

const _buckets = <_Bucket>[
  _Bucket('Suggestions', 'suggestions', false, 'text', 'name'),
  _Bucket('Messages', 'messages', false, 'text', 'name'),
  _Bucket('Library', 'library', false, 'title', 'sid'),
  _Bucket('Health Records', 'health', false, 'title', 'sid'),
  _Bucket('Transport', 'transport', false, 'title', 'route'),
  _Bucket('Online Exams', 'onlineExams', true, 'title', 'subj'),
  _Bucket('Syllabus', 'syllabus', false, 'title', 'subj'),
  _Bucket('Exams', 'exams', false, 'title', 'subj'),
  _Bucket('Receipts', 'receipts', false, 'sid', 'amt'),
  _Bucket('Classes', 'classes', false, 'name', ''),
  _Bucket('Staff', 'teachers', false, 'name', 'subj'),
  _Bucket('Students', 'students', false, 'name', 'cls'),
  _Bucket('Timetable', 'tt', false, 'title', 'cls'),
  _Bucket('Discounts', 'disc', true, 'sid', 'amt'),
  _Bucket('Homework Submissions', 'hwSub', true, 'sid', 'title'),
  _Bucket('Notices', 'notices', false, 'title', 'body'),
  _Bucket('Homework', 'homework', true, 'title', 'subj'),
  _Bucket('Classwork', 'classwork', true, 'title', 'body'),
  _Bucket('Study Material', 'notes', false, 'title', 'subject'),
  _Bucket('Gallery', 'gallery', false, 'title', 'date'),
  _Bucket('Events', 'events', false, 'title', 'body'),
  _Bucket('Surveys', 'surveys', false, 'title', 'body'),
  _Bucket('PTM', 'ptm', false, 'title', 'body'),
  _Bucket('Quizzes', 'quizzes', false, 'title', 'subj'),
  _Bucket('Holidays', 'holidays', false, 'title', 'date'),
  _Bucket('Announcements', 'announces', false, 'title', 'body'),
  _Bucket('Videos', 'videos', true, 'title', 'subj'),
  _Bucket('Fee Heads', 'feeTypes', true, 'name', 'amount'),
  _Bucket('Extra Dues', 'extraDues', true, 'title', 'amount'),
  _Bucket('Notifications', 'notifs', false, 'title', 'body'),
  _Bucket('Results', 'results', false, 'title', 'subj'),
  _Bucket('Marks', 'marks', true, 'title', 'subj'),
  _Bucket('Doubts', 'doubts', false, 'q', 'a'),
];

class _SentItemsScreenState extends State<SentItemsScreen> {
  late Map<String, dynamic> _db = widget.db;
  int _which = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final fresh = await Api.loadAll();
    if (!mounted) return;
    setState(() => _db = fresh);
  }

  _Bucket get _bucket => _buckets[_which];

  List<Map> get _rows {
    final b = _bucket;
    final List raw;
    if (b.inV2) {
      final v2 = (_db['v2'] as Map?) ?? {};
      raw = (v2[b.key] as List?) ?? [];
    } else {
      raw = (_db[b.key] as List?) ?? [];
    }
    return raw.whereType<Map>().toList();
  }

  /// Rewrite the list for the current bucket.
  Future<bool> _write(List<dynamic> list) => Store.update('content', (data) {
        final b = _bucket;
        if (b.inV2) {
          final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
          v2[b.key] = list;
          data['v2'] = v2;
        } else {
          data[b.key] = list;
        }
      });

  Future<void> _delete(Map m) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this?'),
        content: Text('"${m[_bucket.titleField] ?? ''}" will be removed for '
            'everyone it was sent to.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: T.red))),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    final id = '${m['id'] ?? ''}'.trim();
    final list = List<dynamic>.from(
        (_bucket.inV2 ? (((_db['v2'] as Map?) ?? {})[_bucket.key] as List?) : (_db[_bucket.key] as List?)) ??
            []);
    // Older records carry no id, so matching on an empty id removed nothing
    // and the row stayed on screen. Fall back to the title and date.
    final title = '${m[_bucket.titleField] ?? ''}'.trim();
    final date = '${m['date'] ?? ''}'.trim();
    if (id.isNotEmpty) {
      list.removeWhere((x) => x is Map && '${x['id']}' == id);
    } else {
      list.removeWhere((x) =>
          x is Map &&
          '${x[_bucket.titleField] ?? ''}'.trim() == title &&
          '${x['date'] ?? ''}'.trim() == date);
    }
    final ok = await _write(list);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      _msg('Could not delete — check the connection');
      return;
    }
    final cls = '${m['cls'] ?? 'all'}';
    Notify.cls(cls == 'all' ? null : cls, '${_bucket.label} removed',
        'An item was withdrawn by the office.');
    await _reload();
    if (!mounted) return;
    _msg('Deleted and students notified');
  }

  Future<void> _edit(Map m) async {
    final b = _bucket;
    final t = TextEditingController(text: '${m[b.titleField] ?? ''}');
    final s = TextEditingController(text: '${m[b.subField] ?? ''}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${b.label}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: t,
                decoration: InputDecoration(
                    labelText: b.titleField, border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(
                controller: s,
                maxLines: 3,
                decoration: InputDecoration(
                    labelText: b.subField, border: const OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    setState(() => _busy = true);
    final id = '${m['id'] ?? ''}';
    final list = List<dynamic>.from(
        (b.inV2 ? (((_db['v2'] as Map?) ?? {})[b.key] as List?) : (_db[b.key] as List?)) ?? []);
    for (final x in list) {
      if (x is Map && '${x['id']}' == id) {
        x[b.titleField] = t.text.trim();
        x[b.subField] = s.text.trim();
      }
    }
    final ok = await _write(list);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      _msg('Could not save');
      return;
    }
    // Every collection notifies the class it belongs to, so a change never
    // lands silently.
    final cls = '${m['cls'] ?? 'all'}';
    Notify.cls(cls == 'all' ? null : cls, '${b.label} updated',
        t.text.trim().isEmpty ? 'Updated by the office' : t.text.trim());
    await _reload();
    if (!mounted) return;
    _msg('Saved and students notified');
  }

  void _msg(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, 'Sent Items'),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              itemCount: _buckets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(_buckets[i].label),
                selected: _which == i,
                onSelected: (_) => setState(() => _which = i),
                selectedColor: T.navy,
                labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _which == i ? Colors.white : T.ink),
              ),
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? U.empty(Icons.inbox_rounded, 'Nothing here yet',
                    'What you publish under ${_bucket.label} will be listed here so you can edit or remove it.')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final m = rows[i];
                      final title = '${m[_bucket.titleField] ?? ''}';
                      final sub = '${m[_bucket.subField] ?? ''}';
                      final cls = '${m['cls'] ?? 'all'}';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: U.card(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title.isEmpty ? '(no title)' : title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: T.ink)),
                                    if (sub.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(sub,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 11.5, color: T.dim)),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                        '${cls == 'all' ? 'Everyone' : cls}  ·  ${m['date'] ?? ''}',
                                        style: const TextStyle(
                                            fontSize: 11, color: T.dim)),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined,
                                    size: 19, color: T.navy),
                                onPressed: _busy ? null : () => _edit(m),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: T.red),
                                onPressed: _busy ? null : () => _delete(m),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
