import 'package:flutter/material.dart';

import '../engine.dart';
import '../main.dart';
import '../store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'new_match_screen.dart';
import 'scorecard_screen.dart';
import 'setup_innings_screen.dart';

class ScoringScreen extends StatefulWidget {
  final String matchId;

  const ScoringScreen({super.key, required this.matchId});

  @override
  State<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends State<ScoringScreen> {
  bool _recordShot = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumeCheck());
  }

  /// If the app was closed right after a wicket or at the end of an over, the
  /// innings is left without a batter or a bowler. Ask for them straight away
  /// so the user can carry on from where the match stopped.
  Future<void> _resumeCheck() async {
    if (!mounted) return;
    final state = AppScope.of(context);
    final match = state.match(widget.matchId);
    if (match == null || match.innings.isEmpty) return;
    if (match.status == 'completed' || match.status == 'abandoned') return;
    final inn = match.innings.last;
    if (inn.isComplete) return;
    if (inn.bowlerId.isEmpty) {
      await _pickBowler(match, inn);
      if (!mounted) return;
    }
    if (inn.strikerId.isEmpty || inn.nonStrikerId.isEmpty) {
      await _pickNewBatter(match, inn);
      if (!mounted) return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.match(widget.matchId);
    if (match == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Match not found')),
      );
    }
    if (match.innings.isEmpty) {
      return SetupInningsScreen(matchId: match.id);
    }

    final inn = match.innings.last;
    final st = InningsStats.compute(inn, match.settings);
    final target = MatchEngine.targetFor(match, inn);
    final need = MatchEngine.runsNeeded(match);
    final ballsLeft = MatchEngine.ballsRemaining(match);
    final rrr = MatchEngine.requiredRunRate(match);

    final battingName = state.teamNameIn(match, inn.battingTeamId);
    final bowlingName = state.teamNameIn(match, inn.bowlingTeamId);

    final thisOver = _thisOverBalls(inn, match);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              match.displayName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${match.settings.format}'
              '${match.settings.oversPerInnings > 0 ? ' • ${match.settings.oversPerInnings} ov' : ''}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Scorecard',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ScorecardScreen(matchId: match.id),
              ),
            ),
            icon: const Icon(Icons.table_chart_outlined),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => _menu(v, match, inn),
            itemBuilder: (ctx) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'bowler',
                child: Text('Change bowler'),
              ),
              const PopupMenuItem<String>(
                value: 'batter',
                child: Text('Change batter'),
              ),
              const PopupMenuItem<String>(
                value: 'dead',
                child: Text('Record dead ball'),
              ),
              const PopupMenuItem<String>(
                value: 'endinn',
                child: Text('End this innings'),
              ),
              const PopupMenuItem<String>(
                value: 'endmatch',
                child: Text('End match'),
              ),
              const PopupMenuItem<String>(
                value: 'edit',
                child: Text('Edit match settings'),
              ),
              const PopupMenuItem<String>(
                value: 'abandon',
                child: Text('Abandon match'),
              ),
              const PopupMenuItem<String>(
                value: 'delete',
                child: Text('Delete match'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 120),
        children: <Widget>[
          _scoreHeader(
            match: match,
            st: st,
            battingName: battingName,
            bowlingName: bowlingName,
            target: target,
            need: need,
            ballsLeft: ballsLeft,
            rrr: rrr,
          ),
          const SizedBox(height: 10),
          if (match.status == 'completed')
            _completedBanner(match)
          else ...<Widget>[
            _overStrip(thisOver, inn, match),
            const SizedBox(height: 10),
            _battersCard(match, inn, st, state),
            const SizedBox(height: 10),
            _bowlerCard(match, inn, st, state),
            const SizedBox(height: 10),
            if (inn.isComplete && match.innings.length == 1)
              SectionCard(
                title: 'Innings complete',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$battingName scored ${st.runs}/${st.wickets} '
                      'in ${st.oversText} overs.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        await _askSecondInnings(match);
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Start 2nd innings'),
                    ),
                  ],
                ),
              )
            else
              _pad(match, inn),
            const SizedBox(height: 10),
            _commentaryCard(inn, match, state),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------- sub views
  Widget _scoreHeader({
    required Match match,
    required InningsStats st,
    required String battingName,
    required String bowlingName,
    required int? target,
    required int? need,
    required int? ballsLeft,
    required double? rrr,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.pitchDark, AppColors.pitch],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  battingName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'vs $bowlingName',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${st.runs}/${st.wickets}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '(${st.oversText}/${match.settings.oversPerInnings == 0 ? '∞' : match.settings.oversPerInnings})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'CRR ${st.runRate.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (need != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Target ${target ?? 0} • Need $need runs'
                '${ballsLeft != null ? ' in $ballsLeft balls' : ''}'
                '${rrr != null ? ' • RRR ${rrr.toStringAsFixed(2)}' : ''}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _miniStat('Extras', '${st.extrasTotal}'),
              _miniStat('4s', '${st.fours}'),
              _miniStat('6s', '${st.sixes}'),
              _miniStat('Dots', '${st.dots}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _completedBanner(Match match) {
    return SectionCard(
      title: 'Result',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            match.resultText.isEmpty ? 'Match finished' : match.resultText,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ScorecardScreen(matchId: match.id),
              ),
            ),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('View full scorecard'),
          ),
        ],
      ),
    );
  }

  Widget _overStrip(List<BallEvent> balls, Innings inn, Match match) {
    return SectionCard(
      title: 'This over',
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      trailing: Text(
        'Over ${inn.balls.where((b) => b.isLegalDelivery).length ~/ (match.settings.ballsPerOver <= 0 ? 6 : match.settings.ballsPerOver) + 1}',
        style: const TextStyle(fontSize: 11.5),
      ),
      child: SizedBox(
        height: 34,
        child: balls.isEmpty
            ? const Align(
                alignment: Alignment.centerLeft,
                child: Text('New over', style: TextStyle(fontSize: 12)),
              )
            : ListView(
                scrollDirection: Axis.horizontal,
                children: <Widget>[
                  for (final b in balls)
                    Container(
                      width: 32,
                      height: 32,
                      margin: const EdgeInsets.only(right: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: b.isWicket
                            ? AppColors.danger.withOpacity(0.18)
                            : b.totalRuns >= 4
                                ? AppColors.gold.withOpacity(0.20)
                                : AppColors.pitch.withOpacity(0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: b.isWicket
                              ? AppColors.danger
                              : b.totalRuns >= 4
                                  ? AppColors.gold
                                  : AppColors.pitch.withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        b.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: b.isWicket
                              ? AppColors.danger
                              : b.totalRuns >= 4
                                  ? AppColors.gold
                                  : AppColors.pitch,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _battersCard(
    Match match,
    Innings inn,
    InningsStats st,
    AppState state,
  ) {
    Widget row(String id, bool onStrike) {
      final b = st.batters[id];
      final runs = b?.runs ?? 0;
      final balls = b?.balls ?? 0;
      final sr = b?.strikeRate ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 14,
              child: onStrike
                  ? const Icon(Icons.circle, size: 8, color: AppColors.pitch)
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: Text(
                id.isEmpty ? '— select batter —' : state.playerName(id),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: onStrike ? FontWeight.w800 : FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '$runs ($balls)',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 46,
              child: Text(
                'SR ${sr.toStringAsFixed(0)}',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    return SectionCard(
      title: 'Batting',
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        children: <Widget>[
          if (inn.strikerId.isNotEmpty) row(inn.strikerId, true),
          if (inn.nonStrikerId.isNotEmpty) row(inn.nonStrikerId, false),
          if (inn.strikerId.isEmpty || inn.nonStrikerId.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _pickNewBatter(match, inn),
                icon: const Icon(Icons.person_add_alt_1, size: 16),
                label: const Text('Select new batter'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bowlerCard(
    Match match,
    Innings inn,
    InningsStats st,
    AppState state,
  ) {
    final bw = st.bowlers[inn.bowlerId];
    return SectionCard(
      title: 'Bowling',
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      trailing: TextButton(
        onPressed: () => _pickBowler(match, inn),
        child: const Text('CHANGE'),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              inn.bowlerId.isEmpty
                  ? '— select bowler —'
                  : state.playerName(inn.bowlerId),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            bw == null
                ? '-'
                : '${bw.oversText(match.settings.ballsPerOver)}-${bw.runs}-${bw.wickets}',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 60,
            child: Text(
              bw == null ? '' : 'Econ ${bw.economy.toStringAsFixed(1)}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pad(Match match, Innings inn) {
    final disabled = match.status == 'completed' || _busy;
    final extras = <String>['wide', 'noball', 'bye', 'legbye', 'penalty'];
    const extraLabels = <String, String>{
      'wide': 'WIDE',
      'noball': 'NO BALL',
      'bye': 'BYE',
      'legbye': 'LEG BYE',
      'penalty': 'PENALTY',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                for (final r in <int>[0, 1, 2, 3])
                  Expanded(
                    child: _runButton(r, disabled, match, inn),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (final r in <int>[4, 5, 6])
                  Expanded(
                    child: _runButton(r, disabled, match, inn),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 54),
                        ),
                        onPressed:
                            disabled ? null : () => _deadBall(match, inn),
                        child: const Text(
                          'DEAD',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final e in extras)
                  ActionChip(
                    label: Text(
                      extraLabels[e]!,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed:
                        disabled ? null : () => _extrasSheet(match, inn, e),
                  ),
                FilterChip(
                  label: const Text('SHOT DIR', style: TextStyle(fontSize: 11)),
                  selected: _recordShot,
                  onSelected: (v) => setState(() => _recordShot = v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                      ),
                      onPressed: disabled
                          ? null
                          : () => _wicketSheet(match, inn),
                      icon: const Icon(Icons.sports_cricket, size: 18),
                      label: const Text('WICKET'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 50,
                  width: 58,
                  child: OutlinedButton(
                    onPressed: disabled ? null : () => _undo(match, inn),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(58, 50),
                    ),
                    child: const Icon(Icons.undo, size: 20),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _runButton(int runs, bool disabled, Match match, Innings inn) {
    final isFour = runs == 4;
    final isSix = runs == 6;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: SizedBox(
        height: 54,
        child: FilledButton(
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
            backgroundColor: isSix
                ? AppColors.gold
                : isFour
                    ? AppColors.pitchDark
                    : (Theme.of(context).brightness == Brightness.dark
                        ? AppColors.card
                        : const Color(0xFFEDF1F7)),
            foregroundColor: isSix || isFour
                ? Colors.white
                : (Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : AppColors.ink),
            side: isSix || isFour
                ? null
                : BorderSide(color: Theme.of(context).dividerColor),
          ),
          onPressed: disabled ? null : () => _commitBall(match, inn, runs),
          child: Text(
            '$runs',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Widget _commentaryCard(Innings inn, Match match, AppState state) {
    final recent = inn.balls.length <= 8
        ? inn.balls
        : inn.balls.sublist(inn.balls.length - 8);
    return SectionCard(
      title: 'Commentary',
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: recent.isEmpty
          ? const Text('Waiting for the first ball...', style: TextStyle(fontSize: 12))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (var i = recent.length - 1; i >= 0; i--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      _commentaryLine(recent[i], state, match),
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
              ],
            ),
    );
  }

  String _commentaryLine(BallEvent b, AppState state, Match match) {
    final bowler = state.playerShort(b.bowlerId);
    final batter = state.playerShort(b.strikerId);
    if (b.isWicket) {
      return '$bowler to $batter, OUT! ${b.wicketType}'
          '${b.fielderId.isNotEmpty ? ' (${state.playerShort(b.fielderId)})' : ''}';
    }
    if (b.extraType == 'wide') {
      return '$bowler to $batter, wide${b.totalRuns > 1 ? ', ${b.totalRuns} runs' : ''}';
    }
    if (b.extraType == 'noball') {
      return '$bowler to $batter, no ball${b.runsBat > 0 ? ', ${b.runsBat} run(s)' : ''}';
    }
    if (b.extraType == 'bye') {
      return '$bowler to $batter, ${b.extraRuns} bye(s)';
    }
    if (b.extraType == 'legbye') {
      return '$bowler to $batter, ${b.extraRuns} leg bye(s)';
    }
    if (b.totalRuns == 0) {
      return '$bowler to $batter, no run';
    }
    return '$bowler to $batter, ${b.totalRuns} run${b.totalRuns == 1 ? '' : 's'}';
  }

  // --------------------------------------------------------------- actions
  List<BallEvent> _thisOverBalls(Innings inn, Match match) {
    final bpo = match.settings.ballsPerOver <= 0
        ? 6
        : match.settings.ballsPerOver;
    final legal = inn.balls.where((b) => b.isLegalDelivery).length;
    final overStart = legal ~/ bpo * bpo;
    final list = <BallEvent>[];
    var count = 0;
    for (final b in inn.balls) {
      if (b.isLegalDelivery) {
        if (count < overStart) {
          count++;
          continue;
        }
        count++;
      }
      if (count >= overStart) list.add(b);
    }
    return list;
  }

  Future<void> _commitBall(
    Match match,
    Innings inn,
    int runs, {
    String extra = 'none',
  }) async {
    if (_busy) return;
    final state = AppScope.of(context);
    int angle = -1;
    if (_recordShot) {
      final picked = await _pickDirection();
      if (picked == null) return;
      angle = picked;
    }
    setState(() => _busy = true);

    final ball = BallEvent(shotAngle: angle);
    switch (extra) {
      case 'wide':
        ball.extraType = 'wide';
        ball.extraRuns = match.settings.wideRuns + runs;
        ball.runsBat = 0;
        ball.countsAsBall = true;
        break;
      case 'noball':
        ball.extraType = 'noball';
        ball.extraRuns = match.settings.noBallRuns;
        ball.runsBat = runs;
        break;
      case 'bye':
        ball.extraType = 'bye';
        ball.extraRuns = runs == 0 ? 1 : runs;
        break;
      case 'legbye':
        ball.extraType = 'legbye';
        ball.extraRuns = runs == 0 ? 1 : runs;
        break;
      case 'penalty':
        ball.extraType = 'penalty';
        ball.extraRuns = runs == 0 ? 5 : runs;
        break;
      default:
        ball.runsBat = runs;
    }

    if (inn.bowlerId.isEmpty) {
      setState(() => _busy = false);
      await _pickBowler(match, inn);
      if (inn.bowlerId.isEmpty) return;
      setState(() => _busy = true);
    }

    MatchEngine.addBall(match, inn, ball);
    state.touchMatch(match);
    setState(() => _busy = false);
    await _afterBall(match, inn);
  }


  Future<void> _extrasSheet(Match match, Innings inn, String type) async {
    const titles = <String, String>{
      'wide': 'Wide',
      'noball': 'No ball',
      'bye': 'Bye',
      'legbye': 'Leg bye',
      'penalty': 'Penalty runs',
    };
    final title = titles[type] ?? type;
    final isWideOrNoBall = type == 'wide' || type == 'noball';
    final customCtrl = TextEditingController();

    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isWideOrNoBall
                        ? 'Do you want to add runs along with this $title? '
                            'Choose "Only" to record just the $title.'
                        : 'How many runs?',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Theme.of(ctx).brightness == Brightness.dark
                          ? const Color(0xFF9AA7BD)
                          : const Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ActionChip(
                        avatar: const Icon(Icons.block, size: 16),
                        label: Text(
                          isWideOrNoBall ? '$title only (no runs)' : 'None',
                        ),
                        onPressed: () => Navigator.of(ctx).pop(0),
                      ),
                      for (final r in <int>[1, 2, 3, 4, 5])
                        ActionChip(
                          label: Text(isWideOrNoBall ? '$title + $r' : '+ $r'),
                          onPressed: () => Navigator.of(ctx).pop(r),
                        ),
                      for (final r in <int>[6])
                        ActionChip(
                          label: Text(isWideOrNoBall ? '$title + $r' : '+ $r'),
                          onPressed: () => Navigator.of(ctx).pop(r),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: customCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Custom runs',
                            hintText: isWideOrNoBall ? 'extra runs' : 'runs',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(84, 48),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(
                            int.tryParse(customCtrl.text.trim()) ?? 0,
                          ),
                          child: const Text('Add'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (picked == null) return;
    await _commitBall(match, inn, picked, extra: type);
  }

  Future<void> _deadBall(Match match, Innings inn) async {
    final state = AppScope.of(context);
    MatchEngine.addBall(
      match,
      inn,
      BallEvent(countsAsBall: false, isDeadBall: true),
    );
    state.touchMatch(match);
    setState(() {});
  }

  Future<int?> _pickDirection() async {
    const dirs = <String, int>{
      'Straight': 0,
      'Long off': 40,
      'Cover': 65,
      'Point': 100,
      'Third man': 140,
      'Fine leg': 220,
      'Square leg': 260,
      'Mid wicket': 300,
      'Long on': 340,
    };
    return showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Shot direction',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final e in dirs.entries)
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => Navigator.of(ctx).pop(e.value),
                  ),
                ActionChip(
                  label: const Text('Skip'),
                  onPressed: () => Navigator.of(ctx).pop(-1),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _wicketSheet(Match match, Innings inn) async {
    final state = AppScope.of(context);
    final battingSquad =
        inn.battingTeamId == match.teamAId ? match.teamAPlayers : match.teamBPlayers;
    final fieldingSquad =
        inn.bowlingTeamId == match.teamAId ? match.teamAPlayers : match.teamBPlayers;

    String type = 'Bowled';
    String dismissed = inn.strikerId;
    String fielder = '';

    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx2, setLocal) {
            final needsFielder = kFielderWickets.contains(type);
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx2).viewInsets.bottom,
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.8,
                builder: (c, scroll) => Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'Wicket',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx2).pop(
                              <String, String>{
                                'type': type,
                                'dismissed': dismissed,
                                'fielder': fielder,
                              },
                            ),
                            child: const Text('CONFIRM'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        controller: scroll,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: <Widget>[
                          const Text('How out',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final w in kWicketTypes)
                                ChoiceChip(
                                  label: Text(w),
                                  selected: type == w,
                                  onSelected: (_) => setLocal(() => type = w),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text('Batter out',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final id in battingSquad)
                                if (id == inn.strikerId ||
                                    id == inn.nonStrikerId)
                                  ChoiceChip(
                                    label: Text(state.playerName(id)),
                                    selected: dismissed == id,
                                    onSelected: (_) =>
                                        setLocal(() => dismissed = id),
                                  ),
                            ],
                          ),
                          if (needsFielder) ...<Widget>[
                            const SizedBox(height: 16),
                            const Text('Fielder (optional)',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                ChoiceChip(
                                  label: const Text('Not set'),
                                  selected: fielder.isEmpty,
                                  onSelected: (_) => setLocal(() => fielder = ''),
                                ),
                                for (final id in fieldingSquad)
                                  ChoiceChip(
                                    label: Text(state.playerName(id)),
                                    selected: fielder == id,
                                    onSelected: (_) =>
                                        setLocal(() => fielder = id),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null) return;

    final ball = BallEvent(
      isWicket: true,
      wicketType: result['type'] ?? 'Bowled',
      dismissedId: result['dismissed'] ?? inn.strikerId,
      fielderId: result['fielder'] ?? '',
    );
    if (ball.wicketType == 'Retired Hurt') {
      ball.countsAsBall = false;
    }
    MatchEngine.addBall(match, inn, ball);
    state.touchMatch(match);
    await _afterBall(match, inn);
  }

  Future<void> _afterBall(Match match, Innings inn) async {
    final state = AppScope.of(context);
    if (!mounted) return;
    setState(() {});

    final target = MatchEngine.targetFor(match, inn);
    if (MatchEngine.isInningsComplete(match, inn, target: target)) {
      inn.isComplete = true;
      if (match.innings.length == 1) {
        await _askSecondInnings(match);
      } else {
        match.status = 'completed';
        match.resultText =
            MatchEngine.buildResult(match, state.matchTeamNames(match));
        await state.updateMatch(match);
        if (mounted) _showResult(match);
      }
      return;
    }

    if (inn.bowlerId.isEmpty) {
      await _pickBowler(match, inn);
    }
    if (inn.strikerId.isEmpty || inn.nonStrikerId.isEmpty) {
      await _pickNewBatter(match, inn);
    }
  }

  Future<void> _pickBowler(Match match, Innings inn) async {
    final state = AppScope.of(context);
    final squad = inn.bowlingTeamId == match.teamAId
        ? match.teamAPlayers
        : match.teamBPlayers;
    if (squad.isEmpty) return;
    final id = await _pickPlayerSheet(
      title: 'Select bowler',
      ids: squad,
      state: state,
      exclude: '',
    );
    if (id == null) return;
    setState(() {
      inn.bowlerId = id;
      if (!inn.bowlingOrder.contains(id)) inn.bowlingOrder.add(id);
    });
    state.touchMatch(match);
  }

  Future<void> _pickNewBatter(Match match, Innings inn) async {
    final state = AppScope.of(context);
    final squad = inn.battingTeamId == match.teamAId
        ? match.teamAPlayers
        : match.teamBPlayers;
    final available = <String>[];
    for (final id in squad) {
      if (id == inn.strikerId || id == inn.nonStrikerId) continue;
      final alreadyBatted = inn.battingOrder.contains(id);
      if (!alreadyBatted) {
        available.add(id);
      } else if (match.settings.retiredHurtReturns) {
        final st = InningsStats.compute(inn, match.settings);
        final b = st.batters[id];
        if (b != null && b.retiredHurt && !b.isOut) available.add(id);
      }
    }
    if (available.isEmpty) return;
    final id = await _pickPlayerSheet(
      title: 'Select new batter',
      ids: available,
      state: state,
      exclude: '',
    );
    if (id == null) return;
    setState(() {
      if (inn.strikerId.isEmpty) {
        inn.strikerId = id;
      } else {
        inn.nonStrikerId = id;
      }
      if (!inn.battingOrder.contains(id)) inn.battingOrder.add(id);
    });
    state.touchMatch(match);
  }

  Future<String?> _pickPlayerSheet({
    required String title,
    required List<String> ids,
    required AppState state,
    required String exclude,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final id in ids)
                    ListTile(
                      title: Text(state.playerName(id)),
                      subtitle: Text(state.player(id)?.role ?? ''),
                      onTap: () => Navigator.of(ctx).pop(id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _askSecondInnings(Match match) async {
    final state = AppScope.of(context);
    final first = InningsStats.compute(match.innings.first, match.settings);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Innings complete'),
        content: Text(
          'Score: ${first.runs}/${first.wickets} (${first.oversText} ov)\n\n'
          'Start the second innings?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Start 2nd innings'),
          ),
        ],
      ),
    );
    if (proceed != true) {
      state.touchMatch(match);
      return;
    }
    final battingTeamId = match.innings.first.bowlingTeamId;
    final bowlingTeamId = match.innings.first.battingTeamId;
    final battingSquad = battingTeamId == match.teamAId
        ? match.teamAPlayers
        : match.teamBPlayers;
    final bowlingSquad = bowlingTeamId == match.teamAId
        ? match.teamAPlayers
        : match.teamBPlayers;

    if (battingSquad.length < 1 || bowlingSquad.isEmpty) return;

    final striker = await _pickPlayerSheet(
      title: 'Striker',
      ids: battingSquad,
      state: state,
      exclude: '',
    );
    if (striker == null) return;
    final nonStriker = await _pickPlayerSheet(
      title: 'Non-striker',
      ids: battingSquad.where((e) => e != striker).toList(),
      state: state,
      exclude: '',
    );
    final bowler = await _pickPlayerSheet(
      title: 'Opening bowler',
      ids: bowlingSquad,
      state: state,
      exclude: '',
    );
    if (bowler == null) return;

    MatchEngine.startInnings(
      match,
      battingTeamId: battingTeamId,
      bowlingTeamId: bowlingTeamId,
      strikerId: striker,
      nonStrikerId: nonStriker ?? '',
      bowlerId: bowler,
    );
    state.touchMatch(match);
    if (mounted) setState(() {});
  }

  void _showResult(Match match) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Match complete'),
        content: Text(match.resultText),
        actions: <Widget>[
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ScorecardScreen(matchId: match.id),
                ),
              );
            },
            child: const Text('View scorecard'),
          ),
        ],
      ),
    );
  }

  void _undo(Match match, Innings inn) {
    final state = AppScope.of(context);
    if (inn.balls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No ball to undo')),
      );
      return;
    }
    MatchEngine.undoLastBall(match, inn);
    if (match.status == 'completed') {
      match.status = 'live';
      match.resultText = '';
    }
    state.touchMatch(match);
    setState(() {});
  }

  Future<void> _menu(String value, Match match, Innings inn) async {
    final state = AppScope.of(context);
    switch (value) {
      case 'bowler':
        await _pickBowler(match, inn);
        break;
      case 'batter':
        await _pickNewBatter(match, inn);
        break;
      case 'dead':
        MatchEngine.addBall(
          match,
          inn,
          BallEvent(countsAsBall: false, isDeadBall: true),
        );
        state.touchMatch(match);
        setState(() {});
        break;
      case 'endinn':
        inn.isComplete = true;
        if (match.innings.length == 1) {
          await _askSecondInnings(match);
        } else {
          match.status = 'completed';
          match.resultText =
              MatchEngine.buildResult(match, state.matchTeamNames(match));
          await state.updateMatch(match);
        }
        if (mounted) setState(() {});
        break;
      case 'endmatch':
        match.status = 'completed';
        match.resultText =
              MatchEngine.buildResult(match, state.matchTeamNames(match));
        await state.updateMatch(match);
        if (mounted) {
          setState(() {});
          _showResult(match);
        }
        break;
      case 'edit':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NewMatchScreen(existing: match),
          ),
        );
        if (mounted) setState(() {});
        break;
      case 'abandon':
        match.status = 'abandoned';
        match.resultText = 'Match abandoned';
        await state.updateMatch(match);
        if (mounted) setState(() {});
        break;
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete this match?'),
            content: const Text(
              'The whole match and its scorecard will be removed, and the club '
              'leaderboard will be updated. This cannot be undone.',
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
          await state.deleteMatch(match.id);
          if (mounted) Navigator.of(context).pop();
        }
        break;
    }
  }
}
