import 'package:flutter/material.dart';
import 'api.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Everything the office has already sent out, in one place.
///
/// Notices, homework and classwork were written straight to the server and
/// then vanished from view, so a notice posted by mistake could never be
/// taken back. This lists all three with the class each went to, and removes
/// a row on the server when you delete it.
class SentItemsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  const SentItemsScreen({super.key, required this.db});

  @override
  State<SentItemsScreen> createState() => _SentItemsScreenState();
}

class _SentItemsScreenState extends State<SentItemsScreen> {
  late Map<String, dynamic> _db = widget.db;
  String _kind = 'Notices';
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

  List<Map> get _rows {
    final v2 = (_db['v2'] as Map?) ?? {};
    final List raw;
    if (_kind == 'Notices') {
      raw = (_db['notices'] as List?) ?? [];
    } else if (_kind == 'Homework') {
      raw = (v2['homework'] as List?) ?? [];
    } else {
      raw = (v2['classwork'] as List?) ?? [];
    }
    return raw.whereType<Map>().toList();
  }

  Future<void> _delete(Map m) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this?'),
        content: Text('"${m['title'] ?? m['subj'] ?? 'This item'}" will be '
            'removed for every student it was sent to.'),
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
    final id = '${m['id'] ?? ''}';
    final ok = await Store.update('content', (data) {
      if (_kind == 'Notices') {
        final list = List<dynamic>.from((data['notices'] as List?) ?? []);
        list.removeWhere((x) => x is Map && '${x['id']}' == id);
        data['notices'] = list;
      } else {
        final v2 = Map<String, dynamic>.from((data['v2'] as Map?) ?? {});
        final key = _kind == 'Homework' ? 'homework' : 'classwork';
        final list = List<dynamic>.from((v2[key] as List?) ?? []);
        list.removeWhere((x) => x is Map && '${x['id']}' == id);
        v2[key] = list;
        data['v2'] = v2;
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not delete — check the connection'),
          behavior: SnackBarBehavior.floating));
      return;
    }
    await _reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Deleted'), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, 'Sent Items'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                for (final k in ['Notices', 'Homework', 'Classwork'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(k),
                      selected: _kind == k,
                      onSelected: (_) => setState(() => _kind = k),
                      selectedColor: T.navy,
                      labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _kind == k ? Colors.white : T.ink),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? U.empty(Icons.inbox_rounded, 'Nothing sent yet',
                    'Whatever you publish will be listed here so you can remove it later.')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 96),
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final m = rows[i];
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
                                    Text('${m['title'] ?? m['subj'] ?? ''}',
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: T.ink)),
                                    const SizedBox(height: 4),
                                    Text(
                                        '${cls == 'all' ? 'Everyone' : cls}  ·  ${m['date'] ?? ''}',
                                        style: const TextStyle(
                                            fontSize: 11, color: T.dim)),
                                  ],
                                ),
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
