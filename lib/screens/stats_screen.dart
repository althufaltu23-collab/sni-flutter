import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'players_screen.dart';

class StatsScreen extends StatefulWidget {
  final bool standalone;

  const StatsScreen({super.key, this.standalone = false});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  String _board = 'Runs';

  static const List<String> _boards = <String>[
    'Runs',
    'Wickets',
    'MVP',
    'Sixes',
    'Fours',
    'Batting Avg',
    'Economy',
    'Catches',
    'Teams',
    'Captains',
  ];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final careers = state.allCareers();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        automaticallyImplyLeading: widget.standalone,
      ),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                for (final b in _boards)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(b),
                      selected: _board == b,
                      onSelected: (_) => setState(() => _board = b),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _board == 'Teams' || _board == 'Captains'
                ? _teamBoard(context, state)
                : _playerBoard(context, state, careers),
          ),
        ],
      ),
    );
  }

  Widget _playerBoard(
    BuildContext context,
    AppState state,
    Map<String, PlayerCareer> careers,
  ) {
    final list = careers.entries.toList();

    double valueOf(PlayerCareer c) {
      switch (_board) {
        case 'Runs':
          return c.runs.toDouble();
        case 'Wickets':
          return c.wickets.toDouble();
        case 'MVP':
          return c.mvPoints.toDouble();
        case 'Sixes':
          return c.sixes.toDouble();
        case 'Fours':
          return c.fours.toDouble();
        case 'Batting Avg':
          return c.battingAverage;
        case 'Economy':
          return c.ballsBowled == 0 ? 999 : c.economy;
        case 'Catches':
          return (c.catches + c.runOuts + c.stumpings).toDouble();
        default:
          return 0;
      }
    }

    list.sort((a, b) {
      final av = valueOf(a.value);
      final bv = valueOf(b.value);
      if (_board == 'Economy') return av.compareTo(bv);
      return bv.compareTo(av);
    });

    final filtered = list.where((e) => valueOf(e.value) > 0).take(25).toList();
    if (filtered.isEmpty) {
      return const EmptyState(
        icon: Icons.bar_chart_outlined,
        title: 'No data yet',
        message: 'Play a few matches and the leaderboard builds here.',
      );
    }
    final maxVal = valueOf(filtered.first.value);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      itemCount: filtered.length,
      itemBuilder: (ctx, i) {
        final e = filtered[i];
        final p = state.player(e.key);
        final v = valueOf(e.value);
        final display = _board == 'Batting Avg' || _board == 'Economy'
            ? v.toStringAsFixed(2)
            : '${v.toInt()}';
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlayerProfileScreen(playerId: e.key),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: i == 0 ? AppColors.gold : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          p?.name ?? 'Unknown',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: maxVal == 0 ? 0 : v / maxVal,
                            minHeight: 5,
                            backgroundColor:
                                AppColors.pitch.withOpacity(0.12),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.pitch,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    display,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _teamBoard(BuildContext context, AppState state) {
    if (_board == 'Captains') {
      final captains = <String, List<String>>{};
      for (final t in state.teams) {
        if (t.captainId.isNotEmpty) {
          captains.putIfAbsent(t.captainId, () => <String>[]).add(t.id);
        }
      }
      if (captains.isEmpty) {
        return const EmptyState(
          icon: Icons.military_tech_outlined,
          title: 'No captain set',
          message: 'Pick a captain inside a team to see captain rankings.',
        );
      }
      final rows = captains.entries.map((e) {
        var played = 0;
        var won = 0;
        for (final teamId in e.value) {
          final r = state.recordFor(teamId);
          played += r.played;
          won += r.won;
        }
        return <String, dynamic>{
          'name': state.playerName(e.key),
          'played': played,
          'won': won,
          'pct': played == 0 ? 0.0 : won * 100 / played,
        };
      }).toList()
        ..sort((a, b) =>
            (b['pct'] as double).compareTo(a['pct'] as double));
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: <Widget>[
          for (var i = 0; i < rows.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Text(
                  '${i + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                title: Text(rows[i]['name'] as String),
                subtitle: Text(
                  '${rows[i]['won']} won of ${rows[i]['played']} matches',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Text(
                  '${(rows[i]['pct'] as double).toStringAsFixed(0)}%',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      );
    }

    if (state.teams.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No teams yet',
        message: 'Create a team to see team stats here.',
      );
    }
    final rows = state.teams.map((t) {
      final r = state.recordFor(t.id);
      return MapEntry<Team, TeamRecord>(t, r);
    }).toList()
      ..sort((a, b) => b.value.winPercent.compareTo(a.value.winPercent));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: <Widget>[
        for (var i = 0; i < rows.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  TeamBadge(
                    emoji: rows[i].key.emoji,
                    name: rows[i].key.name,
                    colorIndex: rows[i].key.colorIndex,
                    size: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          rows[i].key.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'P ${rows[i].value.played}  W ${rows[i].value.won}  L ${rows[i].value.lost}  T ${rows[i].value.tied}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${rows[i].value.winPercent.toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.pitch,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Reusable leaderboard strip for the home screen (unused placeholder kept
/// small so the file stays self-contained).
class MiniLeaderboard extends StatelessWidget {
  final List<MapEntry<String, int>> rows;

  const MiniLeaderboard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Text('No data', style: TextStyle(fontSize: 12));
    }
    final maxVal = rows.first.value == 0 ? 1 : rows.first.value;
    return Column(
      children: <Widget>[
        for (final r in rows)
          BarRow(
            label: r.key,
            value: '${r.value}',
            fraction: r.value / maxVal,
          ),
      ],
    );
  }
}
