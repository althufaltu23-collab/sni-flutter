import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui.dart';
import 'opener.dart';
import 'store.dart';

/// Homework the students have sent back.
///
/// Reads the hwSubs list on each student's own record, so the office sees every
/// submission with the child's name, the note and the attached file.
class AdminHwSubsScreen extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> db;
  const AdminHwSubsScreen(
      {super.key, required this.students, required this.db});

  @override
  Widget build(BuildContext context) {
    final rows = <Map<String, dynamic>>[];
    for (final s in students) {
      for (final x in ((s['hwSubs'] as List?) ?? [])) {
        if (x is! Map) continue;
        rows.add({
          ...Map<String, dynamic>.from(x),
          '_name': '${s['name'] ?? ''}',
          '_id': '${s['id'] ?? ''}',
          '_cls': '${s['cls'] ?? ''}',
        });
      }
    }
    rows.sort((a, b) => '${b['at'] ?? ''}'.compareTo('${a['at'] ?? ''}'));

    return Scaffold(
      appBar: U.header(context, 'Homework Submissions'),
      backgroundColor: T.canvas,
      body: rows.isEmpty
          ? U.empty(Icons.assignment_turned_in_rounded, 'Nothing Submitted Yet',
              'When a student sends homework back, it appears here.')
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
              Text('${rows.length} submission${rows.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: T.dim)),
              const SizedBox(height: 10),
              ...rows.map((r) {
                final hasFile = '${r['file'] ?? ''}'.isNotEmpty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: T.card,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text('${r['_name']}',
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: T.ink)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: r['done'] == true ? T.green : T.amber,
                                borderRadius: BorderRadius.circular(6)),
                            child: Text(
                                r['done'] == true ? 'Completed' : 'Attached only',
                                style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: r['done'] == true
                                        ? const Color(0xFF1F9D55)
                                        : const Color(0xFFE0912B))),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text('${r['_id']} · ${r['_cls']}',
                            style: const TextStyle(fontSize: 11, color: T.dim)),
                        const SizedBox(height: 8),
                        Text('${r['title'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700, color: T.navy)),
                        if ('${r['note'] ?? ''}'.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('"${r['note']}"',
                              style: const TextStyle(
                                  fontSize: 12.5, color: Color(0xFF5A6577), height: 1.4)),
                        ],
                        const SizedBox(height: 8),
                        Row(children: [
                          Text('${r['at'] ?? ''}'.replaceFirst('T', ' ').split('.').first,
                              style: const TextStyle(fontSize: 11, color: T.dim)),
                          const Spacer(),
                          if (hasFile)
                            TextButton.icon(
                              onPressed: () => Opener.open('${r['file']}'),
                              icon: const Icon(Icons.attach_file_rounded, size: 16),
                              label: const Text('Open file',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          // Submissions piled up forever with no way to clear
                          // one. This removes it from that student's record.
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: T.red),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                        title: const Text('Remove this submission?'),
                                        content: Text(
                                            '${r['_name']}\'s work on "${r['title'] ?? ''}" will be removed.'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              child: const Text('Cancel')),
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              child: const Text('Remove',
                                                  style: TextStyle(color: T.red))),
                                        ],
                                      ));
                              if (ok != true) return;
                              await Store.update('students', (d) {
                                for (final st in (d['students'] as List? ?? [])) {
                                  if (st is Map &&
                                      '${st['id']}' == '${r['_id']}') {
                                    final list = List<dynamic>.from(
                                        (st['hwSubs'] as List?) ?? [])
                                      ..removeWhere((x) =>
                                          x is Map &&
                                          '${x['hw']}' == '${r['hw']}');
                                    st['hwSubs'] = list;
                                  }
                                }
                              });
                              if (!context.mounted) return;
                              Navigator.pop(context);
                            },
                          ),
                        ]),
                      ]),
                );
              }),
            ]),
    );
  }
}
