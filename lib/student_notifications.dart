import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';
import 'ui.dart';

/// Everything the office has sent, kept in the app so a parent can read it
/// later instead of losing it when the push banner disappears.
///
/// A student sees only what was sent to their own class, plus anything sent to
/// everyone. The office sees the whole list.
class StudentNotificationsScreen extends StatefulWidget {
  final Map<String, dynamic> db;
  final Map<String, dynamic>? student;
  final bool allClasses;
  const StudentNotificationsScreen({
    super.key,
    required this.db,
    this.student,
    this.allClasses = false,
  });

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState extends State<StudentNotificationsScreen> {
  late Map<String, dynamic> _db = widget.db;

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

  List<Map> get _visible {
    final raw = (_db['notifs'] as List?) ?? [];
    final list = raw.whereType<Map>().toList();
    if (widget.allClasses) return list;
    final cls = '${widget.student?['cls'] ?? ''}';
    return list
        .where((m) => '${m['cls'] ?? 'all'}' == 'all' || '${m['cls'] ?? ''}' == cls)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    return Scaffold(
      backgroundColor: T.canvas,
      appBar: U.header(context, 'Notifications'),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: list.isEmpty
            ? ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                children: [
                  U.empty(Icons.notifications_none_rounded, 'No notifications yet',
                      'Messages sent by the institute will appear here.'),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final m = list[i];
                  final cls = '${m['cls'] ?? 'all'}';
                  return U.card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.campaign_rounded,
                                size: 18, color: T.navy),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('${m['title'] ?? 'Sri Narayana Institute'}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: T.ink)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${m['body'] ?? ''}',
                            style: const TextStyle(fontSize: 13, height: 1.5)),
                        const SizedBox(height: 8),
                        Text(
                            '${cls == 'all' ? 'Everyone' : cls}  ·  ${m['date'] ?? ''}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
