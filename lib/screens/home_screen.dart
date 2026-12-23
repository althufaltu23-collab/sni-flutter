import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'matches_screen.dart';
import 'new_match_screen.dart';
import 'scorecard_screen.dart';
import 'scoring_screen.dart';
import 'stats_screen.dart';
import 'teams_screen.dart';
import 'tournaments_screen.dart';
import 'players_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final resumable = state.matches
        .where((m) => m.status == 'live' || m.status == 'upcoming')
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final recent = List<Match>.from(state.matches)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: <Widget>[
            Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/icon_512.png',
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'CRICKET SCOREBOOK PRO',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                          color: AppColors.pitch,
                        ),
                      ),
                      Text(
                        '${_greeting()}!',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TournamentsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.emoji_events_outlined),
                  tooltip: 'Tournaments',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: StatTile(
                        value: '${state.matches.length}',
                        label: 'Matches',
                        icon: Icons.sports_cricket,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 40,
                      color: Theme.of(context).dividerColor,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: StatTile(
                        value: '${state.players.length}',
                        label: 'Players',
                        icon: Icons.person,
                        color: AppColors.gold,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 40,
                      color: Theme.of(context).dividerColor,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: StatTile(
                        value: '${state.teams.length}',
                        label: 'Teams',
                        icon: Icons.groups,
                        color: const Color(0xFF2E7DF7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _QuickAction(
                    icon: Icons.add_circle_outline,
                    label: 'New Match',
                    color: AppColors.pitch,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NewMatchScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.groups_outlined,
                    label: 'Teams',
                    color: const Color(0xFF2E7DF7),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TeamsScreen(standalone: true),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _QuickAction(
                    icon: Icons.bar_chart_outlined,
                    label: 'Statistics',
                    color: AppColors.gold,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StatsScreen(standalone: true),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.person_outline,
                    label: 'Players',
                    color: const Color(0xFF9B5DE5),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PlayersScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (resumable.isNotEmpty) ...<Widget>[
              const SizedBox(height: 22),
              const Text(
                'Resume match',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (final m in resumable.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LiveMatchCard(match: m),
                ),
            ],
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Recent Matches',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MatchesScreen(standalone: true),
                    ),
                  ),
                  child: const Text('VIEW ALL'),
                ),
              ],
            ),
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No matches yet. Tap "New Match" to get started.',
                  style: TextStyle(fontSize: 13),
                ),
              )
            else
              for (final m in recent.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MatchTile(match: m),
                ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Row(
            children: <Widget>[
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveMatchCard extends StatelessWidget {
  final Match match;

  const _LiveMatchCard({required this.match});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ScoringScreen(matchId: match.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pill(
                    text: match.status == 'live' ? 'LIVE' : 'NOT STARTED',
                    color: match.status == 'live'
                        ? AppColors.danger
                        : AppColors.gold,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      match.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final inn in match.innings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          state.teamNameIn(match, inn.battingTeamId),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      Text(
                        '${_summary(inn, match)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                match.innings.isEmpty
                    ? 'Tap to set up the toss and start'
                    : 'Tap to resume from where you stopped',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.pitch.withOpacity(0.9),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _summary(Innings inn, Match match) {
    // Lightweight local compute to avoid importing engine in two places.
    var runs = 0;
    var wkts = 0;
    var legal = 0;
    for (final b in inn.balls) {
      runs += b.totalRuns;
      if (b.isWicket && b.wicketType != 'Retired Hurt') wkts++;
      if (b.isLegalDelivery) legal++;
    }
    final bpo = match.settings.ballsPerOver <= 0 ? 6 : match.settings.ballsPerOver;
    return '$runs/$wkts (${legal ~/ bpo}.${legal % bpo})';
  }
}

class MatchTile extends StatelessWidget {
  final Match match;

  const MatchTile({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final color = match.status == 'live'
        ? AppColors.danger
        : match.status == 'completed'
            ? AppColors.pitch
            : AppColors.gold;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (match.status == 'live' || match.status == 'upcoming') {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ScoringScreen(matchId: match.id),
              ),
            );
          } else {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ScorecardScreen(matchId: match.id),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pill(text: match.status.toUpperCase(), color: color),
                  const SizedBox(width: 8),
                  if (match.settings.format.isNotEmpty)
                    Text(
                      match.settings.format,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF9AA7BD)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    shortDate(match.createdAt),
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF7A879E)
                          : const Color(0xFF8A94A6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                match.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (match.innings.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                for (final inn in match.innings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            state.teamNameIn(match, inn.battingTeamId),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(
                          _summary(inn, match),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (match.resultText.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  match.resultText,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.pitch,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _summary(Innings inn, Match match) {
    var runs = 0;
    var wkts = 0;
    var legal = 0;
    for (final b in inn.balls) {
      runs += b.totalRuns;
      if (b.isWicket && b.wicketType != 'Retired Hurt') wkts++;
      if (b.isLegalDelivery) legal++;
    }
    final bpo = match.settings.ballsPerOver <= 0 ? 6 : match.settings.ballsPerOver;
    return '$runs/$wkts (${legal ~/ bpo}.${legal % bpo})';
  }
}
