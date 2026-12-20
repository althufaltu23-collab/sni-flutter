import 'package:flutter/material.dart';

import '../engine.dart';
import '../main.dart';
import '../widgets/common.dart';
import 'scoring_screen.dart';

class SetupInningsScreen extends StatefulWidget {
  final String matchId;

  const SetupInningsScreen({super.key, required this.matchId});

  @override
  State<SetupInningsScreen> createState() => _SetupInningsScreenState();
}

class _SetupInningsScreenState extends State<SetupInningsScreen> {
  String _tossWinner = 'A';
  String _tossDecision = 'Bat';
  String _strikerId = '';
  String _nonStrikerId = '';
  String _bowlerId = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.match(widget.matchId);
    if (match == null) {
      return const Scaffold(body: Center(child: Text('Match not found')));
    }

    final bool aBats;
    if (_tossWinner == 'A') {
      aBats = _tossDecision == 'Bat';
    } else {
      aBats = _tossDecision == 'Bowl';
    }

    final battingSquad =
        aBats ? match.teamAPlayers : match.teamBPlayers;
    final bowlingSquad =
        aBats ? match.teamBPlayers : match.teamAPlayers;
    final battingName = aBats ? match.teamAName : match.teamBName;
    final bowlingName = aBats ? match.teamBName : match.teamAName;

    if (_strikerId.isEmpty && battingSquad.isNotEmpty) {
      _strikerId = battingSquad.first;
    }
    if (_nonStrikerId.isEmpty && battingSquad.length > 1) {
      _nonStrikerId = battingSquad[1];
    }
    if (_bowlerId.isEmpty && bowlingSquad.isNotEmpty) {
      _bowlerId = bowlingSquad.first;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Match Setup')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          SectionCard(
            title: 'Toss (optional)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Toss winner', style: TextStyle(fontSize: 12.5)),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChoiceChip(
                        label: Text(match.teamAName),
                        selected: _tossWinner == 'A',
                        onSelected: (_) => setState(() {
                          _tossWinner = 'A';
                          _resetPlayers();
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(match.teamBName),
                        selected: _tossWinner == 'B',
                        onSelected: (_) => setState(() {
                          _tossWinner = 'B';
                          _resetPlayers();
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Decision', style: TextStyle(fontSize: 12.5)),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Bat first'),
                        selected: _tossDecision == 'Bat',
                        onSelected: (_) => setState(() {
                          _tossDecision = 'Bat';
                          _resetPlayers();
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Bowl first'),
                        selected: _tossDecision == 'Bowl',
                        onSelected: (_) => setState(() {
                          _tossDecision = 'Bowl';
                          _resetPlayers();
                        }),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '$battingName - Opening pair',
            child: Column(
              children: <Widget>[
                _PlayerPicker(
                  label: 'Striker',
                  players: battingSquad,
                  state: state,
                  selected: _strikerId,
                  disabled: _nonStrikerId,
                  onChanged: (v) => setState(() => _strikerId = v),
                ),
                const SizedBox(height: 10),
                _PlayerPicker(
                  label: 'Non-striker',
                  players: battingSquad,
                  state: state,
                  selected: _nonStrikerId,
                  disabled: _strikerId,
                  onChanged: (v) => setState(() => _nonStrikerId = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '$bowlingName - Opening bowler',
            child: _PlayerPicker(
              label: 'Bowler',
              players: bowlingSquad,
              state: state,
              selected: _bowlerId,
              disabled: '',
              onChanged: (v) => setState(() => _bowlerId = v),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              if (_strikerId.isEmpty || _bowlerId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Select a striker and a bowler')),
                );
                return;
              }
              if (_nonStrikerId.isEmpty && battingSquad.length > 1) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Select a non-striker')),
                );
                return;
              }
              MatchEngine.startInnings(
                match,
                battingTeamId:
                    aBats ? match.teamAId : match.teamBId,
                bowlingTeamId:
                    aBats ? match.teamBId : match.teamAId,
                strikerId: _strikerId,
                nonStrikerId: _nonStrikerId,
                bowlerId: _bowlerId,
              );
              if (_tossWinner == 'A') {
                match.tossWinnerId = match.teamAId;
              } else {
                match.tossWinnerId = match.teamBId;
              }
              match.tossDecision = _tossDecision;
              state.touchMatch(match);
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => ScoringScreen(matchId: match.id),
                ),
              );
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Scoring'),
          ),
          const SizedBox(height: 12),
          Text(
            'Team size: ${battingSquad.length} vs ${bowlingSquad.length}  •  '
            'Overs: ${match.settings.oversPerInnings == 0 ? 'unlimited' : match.settings.oversPerInnings}  •  '
            'Wickets: ${MatchEngine.wicketLimit(match, battingSquad.length)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF8A97AD)
                  : const Color(0xFF7A8494),
            ),
          ),
        ],
      ),
    );
  }

  void _resetPlayers() {
    _strikerId = '';
    _nonStrikerId = '';
    _bowlerId = '';
  }
}

class _PlayerPicker extends StatelessWidget {
  final String label;
  final List<String> players;
  final dynamic state;
  final String selected;
  final String disabled;
  final ValueChanged<String> onChanged;

  const _PlayerPicker({
    required this.label,
    required this.players,
    required this.state,
    required this.selected,
    required this.disabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final available =
        players.where((p) => p != disabled).toList();
    return Row(
      children: <Widget>[
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: InputDecorator(
            decoration: const InputDecoration(
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: available.contains(selected)
                    ? selected
                    : (available.isEmpty ? null : available.first),
                isExpanded: true,
                isDense: true,
                items: <DropdownMenuItem<String>>[
                  for (final id in available)
                    DropdownMenuItem<String>(
                      value: id,
                      child: Text(
                        state.playerName(id) as String,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) onChanged(v);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
