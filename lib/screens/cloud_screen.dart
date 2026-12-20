import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cloud.dart';
import '../main.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CloudScreen extends StatefulWidget {
  const CloudScreen({super.key});

  @override
  State<CloudScreen> createState() => _CloudScreenState();
}

class _CloudScreenState extends State<CloudScreen> {
  final TextEditingController _clubCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  bool _busy = false;
  bool _online = true;
  String? _error;
  List<CloudPlayer> _board = <CloudPlayer>[];
  String _sort = 'Runs';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppScope.of(context);
      _clubCtrl.text = state.clubCode;
      if (state.clubCode.isNotEmpty) _refresh();
    });
  }

  @override
  void dispose() {
    _clubCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _refresh() async {
    final state = AppScope.of(context);
    final club = CloudService.normalizeClub(state.clubCode);
    if (club.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await CloudService.leaderboard(club);
      if (!mounted) return;
      setState(() {
        _board = list;
        _online = true;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _online = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _publish() async {
    final state = AppScope.of(context);
    final club = CloudService.normalizeClub(state.clubCode);
    if (club.isEmpty) return;
    final payload = CloudService.payloadFrom(state);
    if (payload.isEmpty) {
      _toast('Play at least one match before publishing');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final count = await CloudService.publish(club, payload);
      await state.markSynced();
      _toast('Published $count players to club $club');
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _online = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _create() async {
    final state = AppScope.of(context);
    final code = CloudService.normalizeClub(_clubCtrl.text);
    if (code.length < 3) {
      _toast('Club code needs at least 3 letters or digits');
      return;
    }
    setState(() => _busy = true);
    try {
      await CloudService.createClub(code, code);
      await state.setClubCode(code);
      _toast('Club $code created. Share this code with your team.');
      if (!mounted) return;
      setState(() {
        _board = <CloudPlayer>[];
        _busy = false;
      });
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e.toString());
    }
  }

  Future<void> _join() async {
    final state = AppScope.of(context);
    final code = CloudService.normalizeClub(_clubCtrl.text);
    if (code.length < 3) {
      _toast('Club code needs at least 3 letters or digits');
      return;
    }
    setState(() => _busy = true);
    bool exists = false;
    try {
      exists = await CloudService.clubExists(code);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not reach the server. Check your internet.');
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    if (!exists) {
      final makeIt = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Club not found'),
          content: Text(
            'There is no club with the code $code yet. '
            'Do you want to create it now?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create it'),
            ),
          ],
        ),
      );
      if (makeIt == true) await _create();
      return;
    }

    await state.setClubCode(code);
    if (!mounted) return;
    setState(() => _board = <CloudPlayer>[]);
    await _refresh();
  }

  Future<void> _leave() async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave club?'),
        content: const Text(
          'This only removes the club code from this phone. '
          'Your matches and player records stay.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.setClubCode('');
      if (!mounted) return;
      setState(() {
        _board = <CloudPlayer>[];
        _clubCtrl.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final joined = state.clubCode.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Leaderboard'),
        actions: <Widget>[
          if (joined)
            IconButton(
              tooltip: 'Leave club',
              onPressed: _leave,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: !joined ? _joinView(state) : _boardView(state),
    );
  }

  // ------------------------------------------------------------- join view
  Widget _joinView(AppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(18),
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
            children: const <Widget>[
              Text(
                'Share scores with your club',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Pick one club code and give it to every member. '
                'Everyone who enters the same code sees the same leaderboard: '
                'runs, wickets, matches and strike rate for every player.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Join a club',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _clubCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Club code',
                  hintText: 'e.g. GULLY2026',
                  prefixIcon: Icon(Icons.groups_outlined),
                ),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 10),
              Text(
                'Use letters and digits only. Members must type the exact same code.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF8A97AD)
                      : const Color(0xFF7A8494),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _create,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Create Club'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _join,
                      icon: const Icon(Icons.login, size: 18),
                      label: const Text('Join Club'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'How it works',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const <Widget>[
              _Bullet('Score matches on your phone as usual. Everything stays offline.'),
              _Bullet('Tap "Publish my stats" when you have internet. Only the totals are uploaded.'),
              _Bullet('Deleting a match also removes it from the club leaderboard.'),
              _Bullet('Every member with the same club code sees the same leaderboard.'),
              _Bullet('Server: free Cloudflare Worker with a D1 database, no account or login needed.'),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ board view
  Widget _boardView(AppState state) {
    final rows = _sorted();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(Icons.groups, color: AppColors.pitch),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              state.clubCode,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Text(
                              state.lastSyncAt > 0
                                  ? 'Last published ${formatDate(state.lastSyncAt)}'
                                  : 'Not published yet',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy club code',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: state.clubCode),
                          );
                          _toast('Club code copied');
                        },
                        icon: const Icon(Icons.copy, size: 18),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: _busy ? null : _refresh,
                        icon: const Icon(Icons.refresh, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _publish,
                          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                          label: Text(_busy ? 'Working...' : 'Publish my stats'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.wifi_off, size: 18, color: AppColors.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Could not reach the server. Your data is safe on this phone.\n$_error',
                      style: const TextStyle(fontSize: 11.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (final s in <String>['Runs', 'Wickets', 'Matches', 'Sixes', 'Catches'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s),
                      selected: _sort == s,
                      onSelected: (_) => setState(() => _sort = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_busy && rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Column(
                children: <Widget>[
                  const Icon(Icons.public_off, size: 40, color: AppColors.pitch),
                  const SizedBox(height: 10),
                  Text(
                    _online
                        ? 'Nobody has published yet. Tap "Publish my stats" first.'
                        : 'No data. Check your internet and pull to refresh.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _row(i + 1, rows[i]),
              ),
        ],
      ),
    );
  }

  List<CloudPlayer> _sorted() {
    final list = List<CloudPlayer>.from(_board);
    switch (_sort) {
      case 'Wickets':
        list.sort((a, b) => b.wickets.compareTo(a.wickets));
        break;
      case 'Matches':
        list.sort((a, b) => b.matches.compareTo(a.matches));
        break;
      case 'Sixes':
        list.sort((a, b) => b.sixes.compareTo(a.sixes));
        break;
      case 'Catches':
        list.sort((a, b) => b.catches.compareTo(a.catches));
        break;
      default:
        list.sort((a, b) => b.runs.compareTo(a.runs));
    }
    return list;
  }

  Widget _row(int rank, CloudPlayer p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 26,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: rank <= 3 ? AppColors.gold : null,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    p.name,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${p.team.isEmpty ? 'No team' : p.team} • ${p.matches} matches • SR ${p.strikeRate.toStringAsFixed(0)}'
                    '${p.ballsBowled > 0 ? ' • Econ ${p.economy.toStringAsFixed(1)}' : ''}',
                    style: const TextStyle(fontSize: 10.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '${p.runs} runs',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.pitch,
                  ),
                ),
                Text(
                  '${p.wickets} wkts • ${p.sixes}x6',
                  style: const TextStyle(fontSize: 10.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;

  const _Bullet(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 5, right: 8),
            child: Icon(Icons.circle, size: 6, color: AppColors.pitch),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
