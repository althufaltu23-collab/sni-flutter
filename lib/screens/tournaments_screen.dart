import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'new_match_screen.dart';

class TournamentsScreen extends StatelessWidget {
  const TournamentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final list = List<Tournament>.from(state.tournaments)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(title: const Text('Tournaments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, state),
        icon: const Icon(Icons.add),
        label: const Text('New Tournament'),
      ),
      body: list.isEmpty
          ? EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'No tournaments yet',
              message:
                  'Create a tournament and add teams. The points table and NRR build automatically.',
              actionLabel: 'Create Tournament',
              onAction: () => _create(context, state),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: list.length,
              itemBuilder: (ctx, i) {
                final t = list[i];
                final matches = state.matches
                    .where((m) => m.tournamentId == t.id)
                    .toList();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TournamentDetailScreen(
                            tournamentId: t.id,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.gold.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                '🏆',
                                style: TextStyle(fontSize: 20),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    t.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${t.teamIds.length} teams • ${matches.length} matches • ${t.format}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _create(BuildContext context, AppState state) async {
    final nameCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    String format = 'League';
    final selected = <String>{};

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx2, setLocal) {
            return AlertDialog(
              title: const Text('New Tournament'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration:
                          const InputDecoration(labelText: 'Tournament name'),
                    ),
                    const SizedBox(height: 12),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Format'),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: format,
                          isExpanded: true,
                          isDense: true,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem<String>(
                              value: 'League',
                              child: Text('League'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'Knockout',
                              child: Text('Knockout'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'League + Knockout',
                              child: Text('League + Knockout'),
                            ),
                          ],
                          onChanged: (v) =>
                              setLocal(() => format = v ?? 'League'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: dateCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Start date (optional)',
                        hintText: 'dd/mm/yyyy',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Teams (${selected.length} selected)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (state.teams.isEmpty)
                      const Text(
                        'Create teams in the Teams tab first.',
                        style: TextStyle(fontSize: 12),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final t in state.teams)
                            FilterChip(
                              label: Text(t.name),
                              selected: selected.contains(t.id),
                              onSelected: (v) => setLocal(() {
                                if (v) {
                                  selected.add(t.id);
                                } else {
                                  selected.remove(t.id);
                                }
                              }),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx2).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    await state.addTournament(
                      Tournament(
                        name: name,
                        format: format,
                        teamIds: selected.toList(),
                        startDate: dateCtrl.text.trim(),
                      ),
                    );
                    if (ctx2.mounted) Navigator.of(ctx2).pop();
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class TournamentDetailScreen extends StatelessWidget {
  final String tournamentId;

  const TournamentDetailScreen({super.key, required this.tournamentId});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = state.tournament(tournamentId);
    if (t == null) {
      return Scaffold(appBar: AppBar(), body: const Text('Not found'));
    }
    final rows = state.pointsTable(tournamentId);
    final matches = state.matches
        .where((m) => m.tournamentId == tournamentId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(
        title: Text(t.name),
        actions: <Widget>[
          IconButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete tournament?'),
                  content: const Text('Matches stay; only the tournament is removed.'),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await state.deleteTournament(tournamentId);
                if (context.mounted) Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NewMatchScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Match'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: <Widget>[
          SectionCard(
            title: 'Points Table',
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: rows.isEmpty
                ? const Text(
                    'Add teams and play matches.',
                    style: TextStyle(fontSize: 12),
                  )
                : Column(
                    children: <Widget>[
                      Row(
                        children: const <Widget>[
                          SizedBox(width: 22, child: Text('#', style: _hStyle)),
                          Expanded(child: Text('Team', style: _hStyle)),
                          SizedBox(
                            width: 26,
                            child: Text('P', style: _hStyle, textAlign: TextAlign.right),
                          ),
                          SizedBox(
                            width: 26,
                            child: Text('W', style: _hStyle, textAlign: TextAlign.right),
                          ),
                          SizedBox(
                            width: 26,
                            child: Text('L', style: _hStyle, textAlign: TextAlign.right),
                          ),
                          SizedBox(
                            width: 30,
                            child: Text('Pts', style: _hStyle, textAlign: TextAlign.right),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text('NRR', style: _hStyle, textAlign: TextAlign.right),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (var i = 0; i < rows.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: <Widget>[
                              SizedBox(
                                width: 22,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  rows[i].name,
                                  style: const TextStyle(fontSize: 12.5),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _num('${rows[i].played}'),
                              _num('${rows[i].won}'),
                              _num('${rows[i].lost}'),
                              SizedBox(
                                width: 30,
                                child: Text(
                                  '${rows[i].points}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 56,
                                child: Text(
                                  rows[i].nrr.toStringAsFixed(2),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Matches',
            child: matches.isEmpty
                ? const Text('No matches yet', style: TextStyle(fontSize: 12))
                : Column(
                    children: <Widget>[
                      for (final m in matches)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  m.displayName,
                                  style: const TextStyle(fontSize: 12.5),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Pill(
                                text: m.status.toUpperCase(),
                                color: m.status == 'completed'
                                    ? AppColors.pitch
                                    : AppColors.gold,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _num(String v) => SizedBox(
        width: 26,
        child: Text(
          v,
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 12.5),
        ),
      );
}

const TextStyle _hStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w700,
  color: AppColors.pitch,
);
