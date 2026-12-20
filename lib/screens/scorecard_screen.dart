import 'package:flutter/material.dart';

import '../engine.dart';
import '../main.dart';
import '../store.dart';
import '../models.dart';
import '../theme.dart';
import '../utils/export.dart';
import 'new_match_screen.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'scoring_screen.dart';

class ScorecardScreen extends StatelessWidget {
  final String matchId;

  const ScorecardScreen({super.key, required this.matchId});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.match(matchId);
    if (match == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Match not found')),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(match.displayName, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            PopupMenuButton<String>(
              onSelected: (v) => _export(context, v, match, state),
              itemBuilder: (ctx) => const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(value: 'pdf', child: Text('Share PDF')),
                PopupMenuItem<String>(value: 'csv', child: Text('Copy CSV')),
                PopupMenuItem<String>(value: 'text', child: Text('Copy scorecard')),
                PopupMenuItem<String>(value: 'edit', child: Text('Edit match')),
                PopupMenuItem<String>(value: 'delete', child: Text('Delete match')),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'Scorecard'),
              Tab(text: 'Charts'),
              Tab(text: 'Info'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            _scorecardTab(context, match, state),
            _chartsTab(context, match, state),
            _infoTab(context, match, state),
          ],
        ),
        floatingActionButton: match.status == 'live' ||
                match.status == 'upcoming'
            ? FloatingActionButton.extended(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ScoringScreen(matchId: match.id),
                  ),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Continue'),
              )
            : null,
      ),
    );
  }

  Future<void> _export(
    BuildContext context,
    String action,
    Match match,
    AppState state,
  ) async {
    try {
      switch (action) {
        case 'pdf':
          final file = await ExportService.buildScorecardPdf(match, state);
          await ExportService.sharePdf(
            file,
            ExportService.shareText(match, state),
          );
          break;
        case 'csv':
          await ExportService.copyToClipboard(
            ExportService.csvFor(match, state),
          );
          _toast(context, 'CSV copied to clipboard');
          break;
        case 'text':
          await ExportService.copyToClipboard(
            ExportService.shareText(match, state),
          );
          _toast(context, 'Scorecard copied to clipboard');
          break;
        case 'edit':
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NewMatchScreen(existing: match),
            ),
          );
          break;
        case 'delete':
          final ok = await _confirmDelete(context, match);
          if (ok && context.mounted) Navigator.of(context).pop();
          break;
      }
    } catch (e) {
      _toast(context, 'Export failed: $e');
    }
  }

  Future<bool> _confirmDelete(BuildContext context, Match match) async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this match?'),
        content: Text(
          '"${match.displayName}" and its full scorecard will be deleted. '
          'Player totals are recalculated and the club leaderboard is updated too. '
          'This cannot be undone.',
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
    if (ok != true) return false;
    await state.deleteMatch(match.id);
    return true;
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _scorecardTab(BuildContext context, Match match, AppState state) {
    if (match.innings.isEmpty) {
      return const EmptyState(
        icon: Icons.sports_cricket,
        title: 'No score yet',
        message: 'Start scoring and the scorecard appears here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      children: <Widget>[
        if (match.resultText.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.pitch.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              match.resultText,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        for (final inn in match.innings) _inningsBlock(context, inn, match, state),
      ],
    );
  }

  Widget _inningsBlock(
    BuildContext context,
    Innings inn,
    Match match,
    AppState state,
  ) {
    final st = InningsStats.compute(inn, match.settings);
    final teamName = state.teamNameMap[inn.battingTeamId] ?? 'Team';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SectionCard(
        title: '$teamName  ${st.runs}/${st.wickets}',
        trailing: Text(
          '(${st.oversText} ov)',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _headerRow(
              <String>['Batter', 'How out', 'R', 'B', '4s', '6s', 'SR'],
            ),
            for (final id in inn.battingOrder)
              if (st.batters[id] != null && st.batters[id]!.batted)
                _battingRow(id, st.batters[id]!, state),
            const Divider(height: 18),
            Row(
              children: <Widget>[
                const Text(
                  'Extras',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Text(
                  '${st.extrasTotal}  (wd ${st.wides}, nb ${st.noBalls}, b ${st.byes}, lb ${st.legByes}, p ${st.penalties})',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const Text(
                  'Total',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  '${st.runs}/${st.wickets}  •  RR ${st.runRate.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (st.fow.isNotEmpty) ...<Widget>[
              const Divider(height: 18),
              const Text(
                'Fall of wickets',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                st.fow
                    .map((f) =>
                        '${f.score}-${f.wicket} (${state.playerShort(f.batterId)}, ${f.oversText})')
                    .join('  •  '),
                style: const TextStyle(fontSize: 11.5, height: 1.4),
              ),
            ],
            const Divider(height: 18),
            _headerRow(
              <String>['Bowler', 'O', 'R', 'W', 'Econ', 'Wd', 'Nb'],
            ),
            for (final id in inn.bowlingOrder)
              if (st.bowlers[id] != null && st.bowlers[id]!.bowled)
                _bowlingRow(id, st.bowlers[id]!, match, state),
          ],
        ),
      ),
    );
  }

  Widget _headerRow(List<String> cells) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(
              cells[0],
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.pitch,
              ),
            ),
          ),
          for (var i = 1; i < cells.length; i++)
            SizedBox(
              width: i == 1 ? 88 : 30,
              child: Text(
                cells[i],
                textAlign: i == 1 ? TextAlign.left : TextAlign.right,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pitch,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _battingRow(String id, BatterStat b, AppState state) {
    final how = b.isOut
        ? '${b.howOut}${b.fielderId.isNotEmpty ? ' ${state.playerShort(b.fielderId)}' : ''}'
        : (b.retiredHurt ? 'Retired hurt' : 'not out');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  state.playerName(id),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  how,
                  style: const TextStyle(fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 88,
            child: const SizedBox.shrink(),
          ),
          _cell('${b.runs}', bold: true),
          _cell('${b.balls}'),
          _cell('${b.fours}'),
          _cell('${b.sixes}'),
          _cell(b.strikeRate.toStringAsFixed(0)),
        ],
      ),
    );
  }

  Widget _bowlingRow(String id, BowlerStat b, Match match, AppState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(
              state.playerName(id),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 88,
            child: Text(
              b.oversText(match.settings.ballsPerOver),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          _cell('${b.runs}', bold: true),
          _cell('${b.wickets}'),
          _cell(b.economy.toStringAsFixed(1)),
          _cell('${b.wides}'),
          _cell('${b.noBalls}'),
        ],
      ),
    );
  }

  Widget _cell(String v, {bool bold = false}) {
    return SizedBox(
      width: 30,
      child: Text(
        v,
        textAlign: TextAlign.right,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
        ),
      ),
    );
  }

  Widget _chartsTab(BuildContext context, Match match, AppState state) {
    final series = <List<int>>[];
    final labels = <String>[];
    for (final inn in match.innings) {
      final st = InningsStats.compute(inn, match.settings);
      series.add(st.worm);
      labels.add(state.teamNameMap[inn.battingTeamId] ?? 'Team');
    }

    final angles = <int>[];
    final runs = <int>[];
    for (final inn in match.innings) {
      for (final b in inn.balls) {
        if (b.shotAngle >= 0) {
          angles.add(b.shotAngle);
          runs.add(b.totalRuns);
        }
      }
    }

    final lastInn = match.innings.isEmpty ? null : match.innings.last;
    final lastStats = lastInn == null
        ? null
        : InningsStats.compute(lastInn, match.settings);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      children: <Widget>[
        SectionCard(
          title: 'Worm Chart (run progression)',
          child: WormChart(
            series: series,
            labels: labels,
            ballsPerOver: match.settings.ballsPerOver,
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Manhattan (runs per over)',
          child: ManhattanChart(
            overRuns: lastStats?.overRuns ?? <int>[],
            ballsPerOver: match.settings.ballsPerOver,
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Wagon Wheel',
          child: WagonWheel(angles: angles, runs: runs),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Partnerships',
          child: _partnerships(lastInn, match, state),
        ),
      ],
    );
  }

  Widget _partnerships(Innings? inn, Match match, AppState state) {
    if (inn == null || inn.balls.isEmpty) {
      return const Text('No data', style: TextStyle(fontSize: 12));
    }
    final partnerships = <String, int>{};
    var currentKey = '${inn.battingOrder.isNotEmpty ? inn.battingOrder.first : ''}';
    for (final b in inn.balls) {
      if (b.isWicket && b.wicketType != 'Retired Hurt') {
        currentKey = 'new_${b.strikerId}';
        continue;
      }
      partnerships[currentKey] = (partnerships[currentKey] ?? 0) + b.totalRuns;
    }
    final entries = partnerships.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) {
      return const Text('No data', style: TextStyle(fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final e in entries.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text('Partnership', style: TextStyle(fontSize: 12)),
                ),
                Text(
                  '${e.value} runs',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _infoTab(BuildContext context, Match match, AppState state) {
    final rows = <String, String>{
      'Format': match.settings.format,
      'Overs': match.settings.oversPerInnings == 0
          ? 'Unlimited'
          : '${match.settings.oversPerInnings}',
      'Wickets limit': match.settings.wicketLimit == 0
          ? 'Auto (${MatchEngine.wicketLimit(match, match.teamAPlayers.length)})'
          : '${match.settings.wicketLimit}',
      'Ball type': match.settings.ballType,
      'Pitch': match.settings.pitchType,
      'Ground': match.settings.ground,
      'Boundary': match.settings.boundaryDistance > 0
          ? '${match.settings.boundaryDistance} m'
          : '',
      'Date': match.settings.matchDate,
      'Time': match.settings.matchTime,
      'Umpire': match.settings.umpire,
      'Scorer': match.settings.scorer,
      'Officials': match.settings.officials,
      'Weather': match.settings.weather,
      'Privacy': match.settings.privacy,
      'Team A': match.teamAName,
      'Team B': match.teamBName,
      'Toss': match.tossDecision.isEmpty
          ? ''
          : '${state.teamNameMap[match.tossWinnerId] ?? ''} won, chose to ${match.tossDecision.toLowerCase()}',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      children: <Widget>[
        SectionCard(
          title: 'Match Info',
          child: Column(
            children: <Widget>[
              for (final e in rows.entries)
                if (e.value.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 110,
                          child: Text(
                            e.key,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.value,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        if (match.notes.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Notes',
            child: Text(match.notes, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
        const SizedBox(height: 12),
        SectionCard(
          title: 'Squads',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                match.teamAName,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                match.teamAPlayers
                    .map((id) => state.playerName(id))
                    .join(', '),
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text(
                match.teamBName,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                match.teamBPlayers
                    .map((id) => state.playerName(id))
                    .join(', '),
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
