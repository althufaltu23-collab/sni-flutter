import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'setup_innings_screen.dart';

class NewMatchScreen extends StatefulWidget {
  final Match? existing;

  const NewMatchScreen({super.key, this.existing});

  @override
  State<NewMatchScreen> createState() => _NewMatchScreenState();
}

class _NewMatchScreenState extends State<NewMatchScreen> {
  final TextEditingController _matchName = TextEditingController();
  final TextEditingController _teamAName = TextEditingController();
  final TextEditingController _teamBName = TextEditingController();
  final TextEditingController _ground = TextEditingController();
  final TextEditingController _umpire = TextEditingController();
  final TextEditingController _scorer = TextEditingController();
  final TextEditingController _officials = TextEditingController();
  final TextEditingController _weather = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _date = TextEditingController();
  final TextEditingController _time = TextEditingController();
  final TextEditingController _boundary = TextEditingController();
  final TextEditingController _maxOversBowler = TextEditingController();

  String _teamAId = '';
  String _teamBId = '';
  List<String> _teamAPlayers = <String>[];
  List<String> _teamBPlayers = <String>[];

  int _teamSize = 0;
  int _overs = 0;
  int _wicketLimit = 0;
  int _ballsPerOver = 6;
  String _format = 'Gully';
  String _ballType = '';
  String _pitchType = '';
  String _privacy = 'Private';
  String _tournamentId = '';
  bool _freeHit = true;
  bool _lastBatterStands = true;
  bool _retiredHurtReturns = true;
  bool _superOver = false;
  int _wideRuns = 1;
  int _noBallRuns = 1;
  bool _advanced = false;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    if (m != null) {
      _matchName.text = m.name;
      _teamAId = m.teamAId;
      _teamBId = m.teamBId;
      _teamAName.text = m.teamAName;
      _teamBName.text = m.teamBName;
      _teamAPlayers = List<String>.from(m.teamAPlayers);
      _teamBPlayers = List<String>.from(m.teamBPlayers);
      _teamSize = m.settings.teamSize;
      _overs = m.settings.oversPerInnings;
      _wicketLimit = m.settings.wicketLimit;
      _ballsPerOver = m.settings.ballsPerOver;
      _format = m.settings.format;
      _ballType = m.settings.ballType;
      _pitchType = m.settings.pitchType;
      _privacy = m.settings.privacy;
      _tournamentId = m.tournamentId;
      _freeHit = m.settings.freeHitEnabled;
      _lastBatterStands = m.settings.lastBatterStands;
      _retiredHurtReturns = m.settings.retiredHurtReturns;
      _superOver = m.settings.superOverEnabled;
      _wideRuns = m.settings.wideRuns;
      _noBallRuns = m.settings.noBallRuns;
      _ground.text = m.settings.ground;
      _umpire.text = m.settings.umpire;
      _scorer.text = m.settings.scorer;
      _officials.text = m.settings.officials;
      _weather.text = m.settings.weather;
      _notes.text = m.notes;
      _date.text = m.settings.matchDate;
      _time.text = m.settings.matchTime;
      _boundary.text =
          m.settings.boundaryDistance > 0 ? '${m.settings.boundaryDistance}' : '';
      _maxOversBowler.text =
          m.settings.maxOversPerBowler > 0 ? '${m.settings.maxOversPerBowler}' : '';
    }
  }

  @override
  void dispose() {
    _matchName.dispose();
    _teamAName.dispose();
    _teamBName.dispose();
    _ground.dispose();
    _umpire.dispose();
    _scorer.dispose();
    _officials.dispose();
    _weather.dispose();
    _notes.dispose();
    _date.dispose();
    _time.dispose();
    _boundary.dispose();
    _maxOversBowler.dispose();
    super.dispose();
  }

  void _pickTeam(String side, Team t) {
    setState(() {
      if (side == 'A') {
        _teamAId = t.id;
        _teamAName.text = t.name;
        _teamAPlayers = List<String>.from(t.playerIds);
      } else {
        _teamBId = t.id;
        _teamBName.text = t.name;
        _teamBPlayers = List<String>.from(t.playerIds);
      }
      if (_teamSize > 0) _trimSquads();
    });
  }

  void _trimSquads() {
    if (_teamSize <= 0) return;
    if (_teamAPlayers.length > _teamSize) {
      _teamAPlayers = _teamAPlayers.take(_teamSize).toList();
    }
    if (_teamBPlayers.length > _teamSize) {
      _teamBPlayers = _teamBPlayers.take(_teamSize).toList();
    }
  }

  Future<void> _addPlayerTo(String side) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(side == 'A' ? 'Add player to Team A' : 'Add player to Team B'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Player name',
            hintText: 'e.g. Rohit',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final state = AppScope.of(context);
    final p = Player(
      name: name,
      teamId: side == 'A' ? _teamAId : _teamBId,
    );
    await state.addPlayer(p);
    setState(() {
      if (side == 'A') {
        _teamAPlayers.add(p.id);
      } else {
        _teamBPlayers.add(p.id);
      }
      _trimSquads();
    });
  }

  Future<void> _selectSquad(String side) async {
    final state = AppScope.of(context);
    final teamId = side == 'A' ? _teamAId : _teamBId;
    final pool = teamId.isNotEmpty
        ? state.playersOfTeam(teamId)
        : state.players;
    if (pool.isEmpty) {
      await _addPlayerTo(side);
      return;
    }
    final current = side == 'A' ? _teamAPlayers : _teamBPlayers;
    final selected = <String>{...current};
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx2, setLocal) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.7,
              builder: (c, scroll) => Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Select playing squad',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx2).pop(
                            selected.toList(),
                          ),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scroll,
                      children: <Widget>[
                        for (final p in pool)
                          CheckboxListTile(
                            value: selected.contains(p.id),
                            title: Text(p.name),
                            subtitle: Text(p.role),
                            onChanged: (v) {
                              setLocal(() {
                                if (v == true) {
                                  selected.add(p.id);
                                } else {
                                  selected.remove(p.id);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (result != null) {
      setState(() {
        if (side == 'A') {
          _teamAPlayers = result;
        } else {
          _teamBPlayers = result;
        }
      });
    }
  }

  Future<void> _start() async {
    final state = AppScope.of(context);
    final nameA = _teamAName.text.trim().isEmpty
        ? 'Team A'
        : _teamAName.text.trim();
    final nameB = _teamBName.text.trim().isEmpty
        ? 'Team B'
        : _teamBName.text.trim();

    if (_teamAPlayers.length < 1) {
      _toast('Add at least one player to Team A');
      return;
    }
    if (_teamBPlayers.length < 1) {
      _toast('Add at least one player to Team B');
      return;
    }

    final settings = MatchSettings(
      teamSize: _teamSize,
      oversPerInnings: _overs,
      ballsPerOver: _ballsPerOver,
      wicketLimit: _wicketLimit,
      format: _format,
      ballType: _ballType,
      pitchType: _pitchType,
      ground: _ground.text.trim(),
      boundaryDistance: int.tryParse(_boundary.text.trim()) ?? 0,
      matchDate: _date.text.trim(),
      matchTime: _time.text.trim(),
      umpire: _umpire.text.trim(),
      scorer: _scorer.text.trim(),
      officials: _officials.text.trim(),
      weather: _weather.text.trim(),
      privacy: _privacy,
      freeHitEnabled: _freeHit,
      lastBatterStands: _lastBatterStands,
      retiredHurtReturns: _retiredHurtReturns,
      maxOversPerBowler: int.tryParse(_maxOversBowler.text.trim()) ?? 0,
      wideRuns: _wideRuns,
      noBallRuns: _noBallRuns,
      superOverEnabled: _superOver,
    );

    if (widget.existing != null) {
      final m = widget.existing!;
      m.name = _matchName.text.trim();
      m.teamAId = _teamAId.trim().isEmpty ? makeId('ta') : _teamAId;
      m.teamBId = _teamBId.trim().isEmpty ? makeId('tb') : _teamBId;
      m.normalizeTeams();
      m.teamAName = nameA;
      m.teamBName = nameB;
      m.teamAPlayers = _teamAPlayers;
      m.teamBPlayers = _teamBPlayers;
      m.settings = settings;
      m.tournamentId = _tournamentId;
      m.notes = _notes.text.trim();
      await state.updateMatch(m);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final match = Match(
      name: _matchName.text.trim(),
      teamAId: _teamAId.trim().isEmpty ? makeId('ta') : _teamAId,
      teamBId: _teamBId.trim().isEmpty ? makeId('tb') : _teamBId,
      teamAName: nameA,
      teamBName: nameB,
      teamAPlayers: _teamAPlayers,
      teamBPlayers: _teamBPlayers,
      settings: settings,
      tournamentId: _tournamentId,
      notes: _notes.text.trim(),
    );
    await state.addMatch(match);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SetupInningsScreen(matchId: match.id),
      ),
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'New Match' : 'Edit Match'),
        actions: <Widget>[
          if (widget.existing == null)
            TextButton(
              onPressed: _start,
              child: const Text('START'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: <Widget>[
          TextField(
            controller: _matchName,
            decoration: const InputDecoration(
              labelText: 'Match Name (optional)',
              hintText: 'e.g. Sunday Gully Cup Final',
              prefixIcon: Icon(Icons.edit_outlined),
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Team Size',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (var i = 2; i <= 11; i++)
                      ChoiceChip(
                        label: Text('$i vs $i'),
                        selected: _teamSize == i,
                        onSelected: (v) {
                          setState(() {
                            _teamSize = v ? i : 0;
                            _trimSquads();
                          });
                        },
                      ),
                    ChoiceChip(
                      label: const Text('Custom'),
                      selected: _teamSize == 0,
                      onSelected: (v) {
                        setState(() => _teamSize = 0);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _teamSize == 0
                      ? 'Set automatically from the squad size.'
                      : '$_teamSize players per team.',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TeamSection(
            title: 'Team A',
            nameController: _teamAName,
            teams: state.teams,
            selectedTeamId: _teamAId,
            playerCount: _teamAPlayers.length,
            playerNames: _teamAPlayers
                .map((id) => state.playerName(id))
                .toList(),
            onPickTeam: (t) => _pickTeam('A', t),
            onAddPlayer: () => _addPlayerTo('A'),
            onSelectSquad: () => _selectSquad('A'),
            onClearTeam: () => setState(() {
              _teamAId = '';
              _teamAName.clear();
              _teamAPlayers = <String>[];
            }),
          ),
          const SizedBox(height: 12),
          _TeamSection(
            title: 'Team B',
            nameController: _teamBName,
            teams: state.teams,
            selectedTeamId: _teamBId,
            playerCount: _teamBPlayers.length,
            playerNames: _teamBPlayers
                .map((id) => state.playerName(id))
                .toList(),
            onPickTeam: (t) => _pickTeam('B', t),
            onAddPlayer: () => _addPlayerTo('B'),
            onSelectSquad: () => _selectSquad('B'),
            onClearTeam: () => setState(() {
              _teamBId = '';
              _teamBName.clear();
              _teamBPlayers = <String>[];
            }),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Match Rules',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Overs per innings',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final o in <int>[1, 2, 5, 6, 8, 10, 15, 20, 25, 50])
                      ChoiceChip(
                        label: Text('$o'),
                        selected: _overs == o,
                        onSelected: (v) =>
                            setState(() => _overs = v ? o : 0),
                      ),
                    ChoiceChip(
                      label: const Text('Unlimited'),
                      selected: _overs == 0,
                      onSelected: (v) => setState(() => _overs = 0),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _NumberField(
                        label: 'Custom overs',
                        value: _overs == 0 ? '' : '$_overs',
                        hint: '0 = unlimited',
                        onChanged: (v) =>
                            setState(() => _overs = int.tryParse(v) ?? 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _NumberField(
                        label: 'Wicket limit',
                        value: _wicketLimit == 0 ? '' : '$_wicketLimit',
                        hint: 'auto',
                        onChanged: (v) => setState(
                          () => _wicketLimit = int.tryParse(v) ?? 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Leave the wicket limit empty to use squad size minus one.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF8A97AD)
                        : const Color(0xFF7A8494),
                  ),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _freeHit,
                  onChanged: (v) => setState(() => _freeHit = v),
                  title: const Text('Free Hit after No Ball'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _lastBatterStands,
                  onChanged: (v) => setState(() => _lastBatterStands = v),
                  title: const Text('Last batter stands alone'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _retiredHurtReturns,
                  onChanged: (v) => setState(() => _retiredHurtReturns = v),
                  title: const Text('Retired Hurt can bat again'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              title: const Text(
                'Advanced Settings (all optional)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Format, ground, umpire and toss can all be skipped',
                style: TextStyle(fontSize: 11.5),
              ),
              initiallyExpanded: _advanced,
              onExpansionChanged: (v) => setState(() => _advanced = v),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: <Widget>[
                _Dropdown(
                  label: 'Format',
                  value: _format,
                  items: kFormats,
                  onChanged: (v) => setState(() => _format = v),
                ),
                const SizedBox(height: 12),
                _Dropdown(
                  label: 'Ball type',
                  value: _ballType.isEmpty ? 'Not set' : _ballType,
                  items: <String>['Not set', ...kBallTypes],
                  onChanged: (v) =>
                      setState(() => _ballType = v == 'Not set' ? '' : v),
                ),
                const SizedBox(height: 12),
                _Dropdown(
                  label: 'Pitch type',
                  value: _pitchType.isEmpty ? 'Not set' : _pitchType,
                  items: <String>['Not set', ...kPitchTypes],
                  onChanged: (v) =>
                      setState(() => _pitchType = v == 'Not set' ? '' : v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ground,
                  decoration: const InputDecoration(labelText: 'Ground'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _boundary,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Boundary distance (m)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _date,
                        decoration: const InputDecoration(
                          labelText: 'Match date',
                          hintText: 'dd/mm/yyyy',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _time,
                        decoration: const InputDecoration(
                          labelText: 'Match time',
                          hintText: '10:00 AM',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _umpire,
                  decoration: const InputDecoration(labelText: 'Umpire'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _scorer,
                  decoration: const InputDecoration(labelText: 'Scorer'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _officials,
                  decoration: const InputDecoration(labelText: 'Match officials'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _weather,
                  decoration: const InputDecoration(labelText: 'Weather notes'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _maxOversBowler,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max overs per bowler (0 = no limit)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _NumberField(
                        label: 'Wide runs',
                        value: '$_wideRuns',
                        hint: '1',
                        onChanged: (v) =>
                            setState(() => _wideRuns = int.tryParse(v) ?? 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _NumberField(
                        label: 'No ball runs',
                        value: '$_noBallRuns',
                        hint: '1',
                        onChanged: (v) =>
                            setState(() => _noBallRuns = int.tryParse(v) ?? 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Dropdown(
                  label: 'Privacy',
                  value: _privacy,
                  items: const <String>['Private', 'Public'],
                  onChanged: (v) => setState(() => _privacy = v),
                ),
                const SizedBox(height: 12),
                _Dropdown(
                  label: 'Tournament',
                  value: state.tournament(_tournamentId)?.name ?? 'None',
                  items: <String>[
                    'None',
                    ...state.tournaments.map((t) => t.name),
                  ],
                  onChanged: (v) {
                    setState(() {
                      if (v == 'None') {
                        _tournamentId = '';
                      } else {
                        final t = state.tournaments.firstWhere(
                          (e) => e.name == v,
                          orElse: () => state.tournaments.first,
                        );
                        _tournamentId = t.id;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _superOver,
                  onChanged: (v) => setState(() => _superOver = v),
                  title: const Text('Super Over on tie'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Match notes'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              widget.existing == null ? 'Start Match Setup' : 'Save Changes',
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamSection extends StatelessWidget {
  final String title;
  final TextEditingController nameController;
  final List<Team> teams;
  final String selectedTeamId;
  final int playerCount;
  final List<String> playerNames;
  final void Function(Team) onPickTeam;
  final VoidCallback onAddPlayer;
  final VoidCallback onSelectSquad;
  final VoidCallback onClearTeam;

  const _TeamSection({
    required this.title,
    required this.nameController,
    required this.teams,
    required this.selectedTeamId,
    required this.playerCount,
    required this.playerNames,
    required this.onPickTeam,
    required this.onAddPlayer,
    required this.onSelectSquad,
    required this.onClearTeam,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      trailing: playerCount > 0
          ? Pill(text: '$playerCount players', color: AppColors.pitch)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: 'Team name',
              hintText: title == 'Team A' ? 'e.g. Gully Tigers' : 'e.g. Street Kings',
            ),
          ),
          if (teams.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: <Widget>[
                  for (final t in teams)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${t.emoji} ${t.name}'),
                        selected: selectedTeamId == t.id,
                        onSelected: (v) {
                          if (v) {
                            onPickTeam(t);
                          } else {
                            onClearTeam();
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddPlayer,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Add player'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSelectSquad,
                  icon: const Icon(Icons.checklist, size: 18),
                  label: const Text('Squad'),
                ),
              ),
            ],
          ),
          if (playerNames.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final n in playerNames) Pill(text: n),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  final String label;
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;

  const _NumberField({
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, hintText: hint),
      onChanged: onChanged,
    );
  }
}

class _Dropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final safeValue = items.contains(value) ? value : items.first;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isExpanded: true,
          isDense: true,
          items: <DropdownMenuItem<String>>[
            for (final i in items)
              DropdownMenuItem<String>(value: i, child: Text(i)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
