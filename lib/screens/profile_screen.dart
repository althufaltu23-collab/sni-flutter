import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'cloud_screen.dart';
import 'players_screen.dart';
import 'teams_screen.dart';
import 'tournaments_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final completed =
        state.matches.where((m) => m.status == 'completed').length;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[AppColors.pitch, AppColors.pitchDark],
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text('🏏', style: TextStyle(fontSize: 26)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          state.ownerName.isEmpty
                              ? 'Cricket Scorer'
                              : state.ownerName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          state.ownerPhone.isEmpty
                              ? 'Cricket Scorebook Pro'
                              : state.ownerPhone,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _editProfile(context),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Overview',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: StatTile(
                    value: '${state.matches.length}',
                    label: 'Matches',
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '$completed',
                    label: 'Completed',
                    color: AppColors.gold,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${state.players.length}',
                    label: 'Players',
                    color: const Color(0xFF2E7DF7),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: '${state.teams.length}',
                    label: 'Teams',
                    color: const Color(0xFF9B5DE5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Appearance',
            child: Column(
              children: <Widget>[
                RadioListTile<ThemeMode>(
                  contentPadding: EdgeInsets.zero,
                  value: ThemeMode.dark,
                  groupValue: state.themeMode,
                  onChanged: (v) => state.setThemeMode(v ?? ThemeMode.dark),
                  title: const Text('Dark mode'),
                ),
                RadioListTile<ThemeMode>(
                  contentPadding: EdgeInsets.zero,
                  value: ThemeMode.light,
                  groupValue: state.themeMode,
                  onChanged: (v) => state.setThemeMode(v ?? ThemeMode.light),
                  title: const Text('Light mode'),
                ),
                RadioListTile<ThemeMode>(
                  contentPadding: EdgeInsets.zero,
                  value: ThemeMode.system,
                  groupValue: state.themeMode,
                  onChanged: (v) => state.setThemeMode(v ?? ThemeMode.system),
                  title: const Text('Follow system'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Manage',
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Players'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PlayersScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Teams'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TeamsScreen(standalone: true),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.emoji_events_outlined),
                  title: const Text('Tournaments'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TournamentsScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('Club Leaderboard (online)'),
                  subtitle: Text(
                    state.clubCode.isEmpty
                        ? 'Join a club to share scores'
                        : 'Club: ${state.clubCode}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CloudScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Data',
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('Export all data (JSON)'),
                  subtitle: const Text(
                    'Copied to your clipboard, save it somewhere safe',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: state.exportJson()),
                    );
                    if (context.mounted) {
                      _toast(context, 'Data copied to clipboard');
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Import data (JSON)'),
                  onTap: () => _import(context),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined),
                  title: const Text('Clear all data'),
                  onTap: () => _clear(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const SectionCard(
            title: 'About',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Cricket Scorebook Pro  •  v1.0.0',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 6),
                Text(
                  'Offline-first cricket scoring, from 2 vs 2 up to 11 vs 11 with custom rules. '
                  'Every option is optional, two team names are enough to start a match.',
                  style: TextStyle(fontSize: 12, height: 1.45),
                ),
                SizedBox(height: 8),
                Text(
                  'All data stays on your phone in local storage. No internet needed.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _editProfile(BuildContext context) async {
    final state = AppScope.of(context);
    final nameCtrl = TextEditingController(text: state.ownerName);
    final phoneCtrl = TextEditingController(text: state.ownerPhone);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (optional)',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await state.setOwner(
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final state = AppScope.of(context);
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import JSON'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Paste backup JSON here',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await state.importJson(ctrl.text.trim());
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                _toast(
                  context,
                  ok ? 'Data imported successfully' : 'That JSON is not valid',
                );
              }
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  Future<void> _clear(BuildContext context) async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all data?'),
        content: const Text(
          'All matches, players, teams and tournaments will be deleted. '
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
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.clearAll();
      if (context.mounted) _toast(context, 'All data cleared');
    }
  }
}
