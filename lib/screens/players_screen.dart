import 'package:flutter/material.dart';

import '../engine.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'teams_screen.dart';

class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    var list = List<Player>.from(state.players);
    if (_query.trim().isNotEmpty) {
      final q = _query.toLowerCase();
      list = list.where((p) => p.name.toLowerCase().contains(q)).toList();
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      appBar: AppBar(title: const Text('Players')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showPlayerEditor(context, state),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Player'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search player...',
                prefixIcon: Icon(Icons.search),
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyState(
                    icon: Icons.person_outline,
                    title: 'No players yet',
                    message: 'Add players, then build a team and start a match.',
                    actionLabel: 'Add Player',
                    onAction: () => showPlayerEditor(context, state),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: list.length,
                    itemBuilder: (ctx, i) {
                      final p = list[i];
                      final c = state.career(p.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: AppColors.pitch.withOpacity(0.16),
                              child: Text(
                                p.name.isEmpty
                                    ? '?'
                                    : p.name[0].toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.pitch,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              p.name,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${p.role}'
                              '${c.matches > 0 ? ' • ${c.matches} matches • ${c.runs} runs • ${c.wickets} wkts' : ''}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PlayerProfileScreen(
                                  playerId: p.id,
                                ),
                              ),
                            ),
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

class PlayerProfileScreen extends StatelessWidget {
  final String playerId;

  const PlayerProfileScreen({super.key, required this.playerId});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = state.player(playerId);
    if (p == null) {
      return Scaffold(appBar: AppBar(), body: const Text('Player not found'));
    }
    final c = state.career(playerId);
    final team = state.team(p.teamId);

    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: <Widget>[
          IconButton(
            onPressed: () => showPlayerEditor(
              context,
              state,
              existing: p,
            ),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            onPressed: () => _delete(context, state),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.pitch.withOpacity(0.16),
                    child: Text(
                      p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.pitch,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${p.role}${team != null ? ' • ${team.name}' : ''}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        if (p.phone.isNotEmpty)
                          Text(
                            p.phone,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Career',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: StatTile(
                    value: '${c.matches}',
                    label: 'Matches',
                    icon: Icons.sports_cricket,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${c.runs}',
                    label: 'Runs',
                    icon: Icons.trending_up,
                    color: AppColors.gold,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${c.wickets}',
                    label: 'Wickets',
                    icon: Icons.sports_baseball,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Batting',
            child: _statsGrid(<String, String>{
              'Innings': '${c.innings}',
              'Not outs': '${c.notOuts}',
              'Runs': '${c.runs}',
              'Balls': '${c.balls}',
              'Average': c.battingAverage.toStringAsFixed(2),
              'Strike rate': c.strikeRate.toStringAsFixed(2),
              'Highest': '${c.highScore}${c.highScoreNotOut ? '*' : ''}',
              'Fours': '${c.fours}',
              'Sixes': '${c.sixes}',
              'Fifties': '${c.fifties}',
              'Hundreds': '${c.hundreds}',
              'Ducks': '${c.ducks}',
            }),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Bowling',
            child: _statsGrid(<String, String>{
              'Balls': '${c.ballsBowled}',
              'Overs': '${c.ballsBowled ~/ 6}.${c.ballsBowled % 6}',
              'Runs given': '${c.runsConceded}',
              'Wickets': '${c.wickets}',
              'Economy': c.economy.toStringAsFixed(2),
              'Average': c.bowlingAverage.toStringAsFixed(2),
              'Best': c.bestBowling,
              '3+ hauls': '${c.threeWicketHauls}',
              '5+ hauls': '${c.fiveWicketHauls}',
            }),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Fielding',
            child: _statsGrid(<String, String>{
              'Catches': '${c.catches}',
              'Run outs': '${c.runOuts}',
              'Stumpings': '${c.stumpings}',
              'MVP points': '${c.mvPoints}',
            }),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Match by match',
            child: _matchLog(state, playerId),
          ),
          if (p.notes.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: 'Notes',
              child: Text(p.notes, style: const TextStyle(fontSize: 12.5)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _matchLog(AppState state, String pid) {
    final matches = List<Match>.from(state.matches)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final rows = <Widget>[];
    for (final m in matches) {
      if (!m.teamAPlayers.contains(pid) && !m.teamBPlayers.contains(pid)) {
        continue;
      }
      final parts = <String>[];
      for (final inn in m.innings) {
        final st = InningsStats.compute(inn, m.settings);
        final bat = st.batters[pid];
        if (bat != null && bat.batted) {
          parts.add('${bat.runs}${bat.isOut ? '' : '*'} (${bat.balls})');
        }
        final bw = st.bowlers[pid];
        if (bw != null && bw.bowled) {
          parts.add('${bw.wickets}/${bw.runs}');
        }
      }
      if (parts.isEmpty) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      m.displayName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      shortDate(m.createdAt),
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                parts.join('  •  '),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (rows.isEmpty) {
      return const Text(
        'No match records yet',
        style: TextStyle(fontSize: 12),
      );
    }
    return Column(children: rows);
  }

  Widget _statsGrid(Map<String, String> data) {
    final entries = data.entries.toList();
    return Wrap(
      spacing: 0,
      runSpacing: 10,
      children: <Widget>[
        for (final e in entries)
          SizedBox(
            width: 110,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  e.value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  e.key,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete player?'),
        content: const Text(
          'The player will be deleted. Past match records stay.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.deletePlayer(playerId);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

/// Small helper used by other screens to render a mini score line.
String miniScore(Innings inn, MatchSettings settings) {
  final st = InningsStats.compute(inn, settings);
  return '${st.runs}/${st.wickets} (${st.oversText})';
}
