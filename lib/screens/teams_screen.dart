import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class TeamsScreen extends StatelessWidget {
  final bool standalone;

  const TeamsScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final teams = List<Team>.from(state.teams)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teams'),
        automaticallyImplyLeading: standalone,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTeamEditor(context, state),
        icon: const Icon(Icons.add),
        label: const Text('New Team'),
      ),
      body: teams.isEmpty
          ? EmptyState(
              icon: Icons.groups_outlined,
              title: 'No teams yet',
              message:
                  'Create a team and add players. Captain, vice-captain and keeper are all optional.',
              actionLabel: 'Create Team',
              onAction: () => showTeamEditor(context, state),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: teams.length,
              itemBuilder: (ctx, i) {
                final t = teams[i];
                final players = state.playersOfTeam(t.id);
                final rec = state.recordFor(t.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TeamDetailScreen(teamId: t.id),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: <Widget>[
                            TeamBadge(
                              emoji: t.emoji,
                              name: t.name,
                              colorIndex: t.colorIndex,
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
                                    '${players.length} players'
                                    '${rec.played > 0 ? ' • ${rec.won}W ${rec.lost}L' : ''}',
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
}

Future<void> showTeamEditor(
  BuildContext context,
  AppState state, {
  Team? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final shortCtrl = TextEditingController(text: existing?.shortName ?? '');
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  String emoji = existing?.emoji ?? '🏏';
  int colorIndex = existing?.colorIndex ?? 0;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx2, setLocal) {
          return AlertDialog(
            title: Text(existing == null ? 'New Team' : 'Edit Team'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Team name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: shortCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Short name (optional)',
                      hintText: 'auto',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Badge',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(ctx2).hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        for (final e in kTeamEmojis)
                          GestureDetector(
                            onTap: () => setLocal(() => emoji = e),
                            child: Container(
                              width: 40,
                              height: 40,
                              margin: const EdgeInsets.only(right: 6),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: emoji == e
                                    ? AppColors.pitch.withOpacity(0.18)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: emoji == e
                                      ? AppColors.pitch
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(e, style: const TextStyle(fontSize: 20)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Colour',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(ctx2).hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      for (var i = 0; i < AppColors.teamPalette.length; i++)
                        GestureDetector(
                          onTap: () => setLocal(() => colorIndex = i),
                          child: Container(
                            width: 26,
                            height: 26,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: AppColors.teamPalette[i],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colorIndex == i
                                    ? Colors.white
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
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
                  if (existing == null) {
                    await state.addTeam(
                      Team(
                        name: name,
                        shortName: shortCtrl.text.trim().isEmpty
                            ? null
                            : shortCtrl.text.trim(),
                        emoji: emoji,
                        colorIndex: colorIndex,
                        notes: notesCtrl.text.trim(),
                      ),
                    );
                  } else {
                    existing.name = name;
                    existing.shortName = shortCtrl.text.trim().isEmpty
                        ? Team.autoShort(name)
                        : shortCtrl.text.trim();
                    existing.emoji = emoji;
                    existing.colorIndex = colorIndex;
                    existing.notes = notesCtrl.text.trim();
                    await state.updateTeam(existing);
                  }
                  if (ctx2.mounted) Navigator.of(ctx2).pop();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
}

class TeamDetailScreen extends StatelessWidget {
  final String teamId;

  const TeamDetailScreen({super.key, required this.teamId});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final team = state.team(teamId);
    if (team == null) {
      return Scaffold(appBar: AppBar(), body: const Text('Team not found'));
    }
    final players = state.playersOfTeam(team.id);
    final rec = state.recordFor(team.id);
    final matches = state.matches
        .where((m) => m.teamAId == team.id || m.teamBId == team.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(
        title: Text(team.name),
        actions: <Widget>[
          IconButton(
            onPressed: () => showTeamEditor(context, state, existing: team),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            onPressed: () => _confirmDelete(context, state, team),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showPlayerEditor(context, state, teamId: team.id),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Player'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: <Widget>[
          SectionCard(
            child: Row(
              children: <Widget>[
                TeamBadge(
                  emoji: team.emoji,
                  name: team.name,
                  colorIndex: team.colorIndex,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        team.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${players.length} players • ${rec.played} matches',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Record',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: StatTile(value: '${rec.played}', label: 'Played'),
                ),
                Expanded(
                  child: StatTile(
                    value: '${rec.won}',
                    label: 'Won',
                    color: AppColors.pitch,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${rec.lost}',
                    label: 'Lost',
                    color: AppColors.danger,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${rec.winPercent.toStringAsFixed(0)}%',
                    label: 'Win %',
                    color: AppColors.gold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Squad',
            trailing: Text(
              '${players.length}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            child: players.isEmpty
                ? const Text(
                    'No players yet. Tap "Add Player" to add the first one.',
                    style: TextStyle(fontSize: 12),
                  )
                : Column(
                    children: <Widget>[
                      for (final p in players)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                AppColors.pitch.withOpacity(0.16),
                            child: Text(
                              p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pitch,
                              ),
                            ),
                          ),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                          subtitle: Text(
                            <String>[
                              p.role,
                              if (p.id == team.captainId) 'Captain',
                              if (p.id == team.viceCaptainId) 'Vice-captain',
                              if (p.id == team.keeperId) 'Keeper',
                            ].join(' • '),
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () => showPlayerEditor(
                            context,
                            state,
                            teamId: team.id,
                            existing: p,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Roles (optional)',
            child: Column(
              children: <Widget>[
                _roleRow(
                  context,
                  label: 'Captain',
                  value: state.playerName(team.captainId),
                  onTap: () => _pickRole(context, state, team, players, 'cap'),
                ),
                _roleRow(
                  context,
                  label: 'Vice-captain',
                  value: state.playerName(team.viceCaptainId),
                  onTap: () => _pickRole(context, state, team, players, 'vc'),
                ),
                _roleRow(
                  context,
                  label: 'Wicketkeeper',
                  value: state.playerName(team.keeperId),
                  onTap: () => _pickRole(context, state, team, players, 'wk'),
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
                      for (final m in matches.take(10))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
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

  Widget _roleRow(
    BuildContext context, {
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 13)),
      subtitle: Text(value, style: const TextStyle(fontSize: 11.5)),
      trailing: const Icon(Icons.edit_outlined, size: 16),
      onTap: onTap,
    );
  }

  Future<void> _pickRole(
    BuildContext context,
    AppState state,
    Team team,
    List<Player> players,
    String kind,
  ) async {
    if (players.isEmpty) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            ListTile(
              title: const Text('None'),
              onTap: () => Navigator.of(ctx).pop(''),
            ),
            for (final p in players)
              ListTile(
                title: Text(p.name),
                onTap: () => Navigator.of(ctx).pop(p.id),
              ),
          ],
        ),
      ),
    );
    if (id == null) return;
    if (kind == 'cap') team.captainId = id;
    if (kind == 'vc') team.viceCaptainId = id;
    if (kind == 'wk') team.keeperId = id;
    await state.updateTeam(team);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppState state,
    Team team,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete team?'),
        content: Text('${team.name} will be deleted.'),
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
      await state.deleteTeam(team.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

Future<void> showPlayerEditor(
  BuildContext context,
  AppState state, {
  String teamId = '',
  Player? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  String role = existing?.role ?? 'Batter';
  String team = existing?.teamId ?? teamId;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx2, setLocal) {
          return AlertDialog(
            title: Text(existing == null ? 'Add Player' : 'Edit Player'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: nameCtrl,
                    autofocus: existing == null,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: kPlayerRoles.contains(role) ? role : kPlayerRoles.first,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: <DropdownMenuItem<String>>[
                      for (final r in kPlayerRoles)
                        DropdownMenuItem<String>(value: r, child: Text(r)),
                    ],
                    onChanged: (v) {
                      if (v != null) setLocal(() => role = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: state.team(team) != null ? team : '',
                    decoration: const InputDecoration(labelText: 'Team (optional)'),
                    items: <DropdownMenuItem<String>>[
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('No team'),
                      ),
                      for (final t in state.teams)
                        DropdownMenuItem<String>(
                          value: t.id,
                          child: Text(t.name),
                        ),
                    ],
                    onChanged: (v) => setLocal(() => team = v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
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
                  if (existing == null) {
                    await state.addPlayer(
                      Player(
                        name: name,
                        role: role,
                        teamId: team,
                        phone: phoneCtrl.text.trim(),
                        notes: notesCtrl.text.trim(),
                      ),
                    );
                  } else {
                    existing.name = name;
                    existing.role = role;
                    existing.teamId = team;
                    existing.phone = phoneCtrl.text.trim();
                    existing.notes = notesCtrl.text.trim();
                    await state.updatePlayer(existing);
                  }
                  if (ctx2.mounted) Navigator.of(ctx2).pop();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
}
