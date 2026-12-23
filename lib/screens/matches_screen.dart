import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'new_match_screen.dart';
import 'scorecard_screen.dart';
import 'scoring_screen.dart';

class MatchesScreen extends StatefulWidget {
  final bool standalone;

  const MatchesScreen({super.key, this.standalone = false});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    var list = List<Match>.from(state.matches)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (_filter != 'All') {
      final f = _filter.toLowerCase();
      list = list.where((m) {
        if (f == 'live') return m.status == 'live';
        if (f == 'upcoming') return m.status == 'upcoming';
        if (f == 'completed') return m.status == 'completed';
        return true;
      }).toList();
    }
    if (_query.trim().isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((m) =>
              m.displayName.toLowerCase().contains(q) ||
              m.teamAName.toLowerCase().contains(q) ||
              m.teamBName.toLowerCase().contains(q))
          .toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Matches'),
        automaticallyImplyLeading: widget.standalone,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NewMatchScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New Match'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search matches, teams...',
                prefixIcon: Icon(Icons.search),
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                for (final f in <String>['All', 'Live', 'Upcoming', 'Completed'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: list.isEmpty
                ? EmptyState(
                    icon: Icons.sports_cricket_outlined,
                    title: 'No matches found',
                    message:
                        'Create a new match, from 2 vs 2 up to 11 vs 11.',
                    actionLabel: 'New Match',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NewMatchScreen(),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: list.length,
                    itemBuilder: (ctx, i) {
                      final m = list[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GestureDetector(
                          onLongPress: () => _confirmDelete(m),
                          child: MatchCard(match: m),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Match m) async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete match?'),
        content: Text('"${m.displayName}" will be permanently deleted.'),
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
      await state.deleteMatch(m.id);
    }
  }
}

/// Shared tile used by Home and Matches list.
class MatchCard extends StatelessWidget {
  final Match match;

  const MatchCard({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          final route = (match.status == 'live' || match.status == 'upcoming')
              ? MaterialPageRoute<void>(
                  builder: (_) => ScoringScreen(matchId: match.id),
                )
              : MaterialPageRoute<void>(
                  builder: (_) => ScorecardScreen(matchId: match.id),
                );
          Navigator.of(context).push(route);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      match.displayName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Pill(
                    text: match.status.toUpperCase(),
                    color: match.status == 'live'
                        ? AppColors.danger
                        : match.status == 'completed'
                            ? AppColors.pitch
                            : AppColors.gold,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${match.teamAName} vs ${match.teamBName}',
                style: const TextStyle(fontSize: 12),
              ),
              if (match.resultText.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  match.resultText,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.pitch,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (match.status == 'live' || match.status == 'upcoming') ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    const Icon(Icons.play_circle_outline,
                        size: 15, color: AppColors.pitch),
                    const SizedBox(width: 5),
                    Text(
                      match.innings.isEmpty
                          ? 'Tap to set up and start'
                          : 'Tap to resume',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.pitch,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
