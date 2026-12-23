import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'engine.dart';
import 'models.dart';

class PlayerCareer {
  final String playerId;
  int matches = 0;
  int innings = 0;
  int notOuts = 0;
  int runs = 0;
  int balls = 0;
  int fours = 0;
  int sixes = 0;
  int highScore = 0;
  bool highScoreNotOut = false;
  int fifties = 0;
  int hundreds = 0;
  int ducks = 0;
  int ballsBowled = 0;
  int runsConceded = 0;
  int wickets = 0;
  int bestBowlWickets = 0;
  int bestBowlRuns = 9999;
  int fiveWicketHauls = 0;
  int threeWicketHauls = 0;
  int catches = 0;
  int runOuts = 0;
  int stumpings = 0;

  PlayerCareer(this.playerId);

  double get battingAverage {
    final outs = innings - notOuts;
    if (outs <= 0) return runs.toDouble();
    return runs / outs;
  }

  double get strikeRate => balls == 0 ? 0 : runs * 100 / balls;

  double get economy => ballsBowled == 0 ? 0 : runsConceded * 6 / ballsBowled;

  double get bowlingAverage => wickets == 0 ? 0 : runsConceded / wickets;

  String get bestBowling =>
      bestBowlWickets == 0 ? '-' : '$bestBowlWickets/$bestBowlRuns';

  int get mvPoints => runs + wickets * 20 + catches * 8 + runOuts * 8 + stumpings * 8;
}

class TeamRecord {
  final String teamId;
  int played = 0;
  int won = 0;
  int lost = 0;
  int tied = 0;
  int runsFor = 0;
  int runsAgainst = 0;
  int ballsFor = 0;
  int ballsAgainst = 0;

  TeamRecord(this.teamId);

  double get winPercent => played == 0 ? 0 : won * 100 / played;
}

class AppState extends ChangeNotifier {
  static const String _storageKey = 'cricket_scorebook_pro_v1';

  final List<Player> players = <Player>[];
  final List<Team> teams = <Team>[];
  final List<Match> matches = <Match>[];
  final List<Tournament> tournaments = <Tournament>[];

  String ownerName = '';
  String ownerPhone = '';
  String clubCode = '';
  int lastSyncAt = 0;
  ThemeMode themeMode = ThemeMode.dark;
  bool loaded = false;

  Timer? _saveTimer;

  // ---------------------------------------------------------------- lookup
  Player? player(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  Team? team(String id) {
    for (final t in teams) {
      if (t.id == id) return t;
    }
    return null;
  }

  Match? match(String id) {
    for (final m in matches) {
      if (m.id == id) return m;
    }
    return null;
  }

  Tournament? tournament(String id) {
    for (final t in tournaments) {
      if (t.id == id) return t;
    }
    return null;
  }

  String playerName(String id) {
    final p = player(id);
    return p == null ? 'Unknown' : p.name;
  }

  String playerShort(String id) {
    final p = player(id);
    return p == null ? 'Unknown' : p.shortName;
  }

  Map<String, String> get teamNameMap => <String, String>{
        for (final t in teams) t.id: t.name,
      };

  /// Names for the two sides of one match, even when the teams were typed in
  /// by hand and never saved as a Team.
  Map<String, String> matchTeamNames(Match m) => <String, String>{
        m.teamAId: m.teamAName,
        m.teamBId: m.teamBName,
      };

  String teamNameIn(Match m, String teamId) {
    if (teamId == m.teamAId) return m.teamAName;
    if (teamId == m.teamBId) return m.teamBName;
    return teamNameMap[teamId] ?? 'Team';
  }

  List<Player> playersOfTeam(String teamId) {
    final t = team(teamId);
    if (t == null) return <Player>[];
    final list = <Player>[];
    for (final id in t.playerIds) {
      final p = player(id);
      if (p != null) list.add(p);
    }
    return list;
  }

  // ------------------------------------------------------------- mutations
  Future<void> addPlayer(Player p) async {
    players.add(p);
    if (p.teamId.isNotEmpty) {
      final t = team(p.teamId);
      if (t != null && !t.playerIds.contains(p.id)) t.playerIds.add(p.id);
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> updatePlayer(Player p) async {
    final i = players.indexWhere((e) => e.id == p.id);
    if (i >= 0) players[i] = p;
    for (final t in teams) {
      if (p.teamId.isNotEmpty && t.id == p.teamId) {
        if (!t.playerIds.contains(p.id)) t.playerIds.add(p.id);
      } else {
        t.playerIds.remove(p.id);
      }
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> deletePlayer(String id) async {
    players.removeWhere((e) => e.id == id);
    for (final t in teams) {
      t.playerIds.remove(id);
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> addTeam(Team t) async {
    teams.add(t);
    _scheduleSave();
    notifyListeners();
  }

  Future<void> updateTeam(Team t) async {
    final i = teams.indexWhere((e) => e.id == t.id);
    if (i >= 0) teams[i] = t;
    _scheduleSave();
    notifyListeners();
  }

  Future<void> deleteTeam(String id) async {
    teams.removeWhere((e) => e.id == id);
    for (final p in players) {
      if (p.teamId == id) p.teamId = '';
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> addMatch(Match m) async {
    matches.add(m);
    _scheduleSave();
    notifyListeners();
  }

  Future<void> updateMatch(Match m) async {
    final i = matches.indexWhere((e) => e.id == m.id);
    if (i >= 0) matches[i] = m;
    m.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _scheduleSave();
    notifyListeners();
  }

  void touchMatch(Match m) {
    m.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _scheduleSave();
    notifyListeners();
  }

  Future<void> deleteMatch(String id) async {
    matches.removeWhere((e) => e.id == id);
    _scheduleSave();
    notifyListeners();
    await _republishClub();
  }

  /// After a delete, push the fresh totals so the club leaderboard drops the
  /// match too. Silent on failure: local data is already correct.
  Future<void> _republishClub() async {
    if (clubCode.isEmpty) return;
    try {
      final payload = CloudService.payloadFrom(this);
      await CloudService.publish(clubCode, payload);
      lastSyncAt = DateTime.now().millisecondsSinceEpoch;
      _scheduleSave();
      notifyListeners();
    } catch (_) {
      // Offline or server down: the next publish will fix it.
    }
  }

  Future<void> addTournament(Tournament t) async {
    tournaments.add(t);
    _scheduleSave();
    notifyListeners();
  }

  Future<void> updateTournament(Tournament t) async {
    final i = tournaments.indexWhere((e) => e.id == t.id);
    if (i >= 0) tournaments[i] = t;
    _scheduleSave();
    notifyListeners();
  }

  Future<void> deleteTournament(String id) async {
    tournaments.removeWhere((e) => e.id == id);
    for (final m in matches) {
      if (m.tournamentId == id) m.tournamentId = '';
    }
    _scheduleSave();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    _scheduleSave();
  }

  Future<void> setOwner({String? name, String? phone}) async {
    if (name != null) ownerName = name;
    if (phone != null) ownerPhone = phone;
    notifyListeners();
    _scheduleSave();
  }

  Future<void> setClubCode(String code) async {
    clubCode = code;
    notifyListeners();
    _scheduleSave();
  }

  Future<void> markSynced() async {
    lastSyncAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    _scheduleSave();
  }

  // ------------------------------------------------------------ statistics
  PlayerCareer career(String playerId) {
    final c = PlayerCareer(playerId);
    for (final m in matches) {
      var played = false;
      if (m.teamAPlayers.contains(playerId) || m.teamBPlayers.contains(playerId)) {
        played = true;
      }
      if (played) c.matches++;

      for (final inn in m.innings) {
        final st = InningsStats.compute(inn, m.settings);
        if (inn.battingOrder.contains(playerId)) {
          final b = st.batters[playerId];
          if (b != null && b.batted) {
            c.innings++;
            c.runs += b.runs;
            c.balls += b.balls;
            c.fours += b.fours;
            c.sixes += b.sixes;
            if (!b.isOut) c.notOuts++;
            if (b.runs > c.highScore) {
              c.highScore = b.runs;
              c.highScoreNotOut = !b.isOut;
            }
            if (b.runs >= 100) {
              c.hundreds++;
            } else if (b.runs >= 50) {
              c.fifties++;
            }
            if (b.runs == 0 && b.isOut) c.ducks++;
          }
        }
        if (inn.bowlingOrder.contains(playerId)) {
          final b = st.bowlers[playerId];
          if (b != null && b.bowled) {
            c.ballsBowled += b.balls;
            c.runsConceded += b.runs;
            c.wickets += b.wickets;
            if (b.wickets >= 5) c.fiveWicketHauls++;
            if (b.wickets >= 3) c.threeWicketHauls++;
            if (b.wickets > c.bestBowlWickets ||
                (b.wickets == c.bestBowlWickets && b.runs < c.bestBowlRuns)) {
              if (b.wickets > 0) {
                c.bestBowlWickets = b.wickets;
                c.bestBowlRuns = b.runs;
              }
            }
          }
        }
        for (final ball in inn.balls) {
          if (!ball.isWicket) continue;
          if (ball.wicketType == 'Caught' && ball.fielderId == playerId) {
            c.catches++;
          }
          if (ball.wicketType == 'Run Out' && ball.fielderId == playerId) {
            c.runOuts++;
          }
          if (ball.wicketType == 'Stumped' && ball.fielderId == playerId) {
            c.stumpings++;
          }
        }
      }
    }
    return c;
  }

  Map<String, PlayerCareer> allCareers() {
    final map = <String, PlayerCareer>{};
    for (final p in players) {
      map[p.id] = career(p.id);
    }
    return map;
  }

  TeamRecord recordFor(String teamId) {
    final r = TeamRecord(teamId);
    for (final m in matches) {
      if (m.status != 'completed') continue;
      final isA = m.teamAId == teamId;
      final isB = m.teamBId == teamId;
      if (!isA && !isB) continue;
      r.played++;
      for (final inn in m.innings) {
        final st = InningsStats.compute(inn, m.settings);
        if (inn.battingTeamId == teamId) {
          r.runsFor += st.runs;
          r.ballsFor += st.legalBalls;
        } else {
          r.runsAgainst += st.runs;
          r.ballsAgainst += st.legalBalls;
        }
      }
      final text = m.resultText.toLowerCase();
      final teamName = (team(teamId)?.name ?? '').toLowerCase();
      if (text.contains('tied') || text.contains('tie')) {
        r.tied++;
      } else if (teamName.isNotEmpty && text.contains(teamName)) {
        r.won++;
      } else if (text.isNotEmpty) {
        r.lost++;
      }
    }
    return r;
  }

  /// Points table for a tournament.
  List<TournamentRow> pointsTable(String tournamentId) {
    final t = tournament(tournamentId);
    if (t == null) return <TournamentRow>[];
    final rows = <String, TournamentRow>{};
    for (final id in t.teamIds) {
      rows[id] = TournamentRow(
        teamId: id,
        name: team(id)?.name ?? 'Team',
      );
    }
    for (final m in matches) {
      if (m.tournamentId != tournamentId) continue;
      if (m.status != 'completed') continue;
      final a = rows[m.teamAId];
      final b = rows[m.teamBId];
      if (a == null || b == null) continue;
      for (final inn in m.innings) {
        final st = InningsStats.compute(inn, m.settings);
        final row = rows[inn.battingTeamId];
        if (row == null) continue;
        row.runsFor += st.runs;
        row.oversFaced += st.legalBalls;
        final other = inn.battingTeamId == m.teamAId ? b : a;
        other.runsAgainst += st.runs;
        other.oversBowled += st.legalBalls;
      }
      a.played++;
      b.played++;
      final text = m.resultText.toLowerCase();
      final aName = (team(m.teamAId)?.name ?? '').toLowerCase();
      if (text.contains('tied')) {
        a.tied++;
        b.tied++;
      } else if (aName.isNotEmpty && text.contains(aName)) {
        a.won++;
        b.lost++;
      } else {
        b.won++;
        a.lost++;
      }
    }
    final list = rows.values.toList();
    list.sort((x, y) {
      if (y.points != x.points) return y.points.compareTo(x.points);
      return y.nrr.compareTo(x.nrr);
    });
    return list;
  }

  // ------------------------------------------------------------ persistence
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        players.clear();
        teams.clear();
        matches.clear();
        tournaments.clear();
        for (final e in (map['players'] as List? ?? <dynamic>[])) {
          players.add(Player.fromJson(Map<String, dynamic>.from(e as Map)));
        }
        for (final e in (map['teams'] as List? ?? <dynamic>[])) {
          teams.add(Team.fromJson(Map<String, dynamic>.from(e as Map)));
        }
        for (final e in (map['matches'] as List? ?? <dynamic>[])) {
          final m = Match.fromJson(Map<String, dynamic>.from(e as Map));
          m.normalizeTeams();
          matches.add(m);
        }
        for (final e in (map['tournaments'] as List? ?? <dynamic>[])) {
          tournaments.add(
              Tournament.fromJson(Map<String, dynamic>.from(e as Map)));
        }
        ownerName = (map['ownerName'] ?? '').toString();
        ownerPhone = (map['ownerPhone'] ?? '').toString();
        clubCode = (map['clubCode'] ?? '').toString();
        lastSyncAt = map['lastSyncAt'] is int ? map['lastSyncAt'] as int : 0;
        final tm = (map['themeMode'] ?? 'dark').toString();
        themeMode = tm == 'light'
            ? ThemeMode.light
            : tm == 'system'
                ? ThemeMode.system
                : ThemeMode.dark;
      }
    } catch (_) {
      // Corrupt data should never block the app from opening.
    }
    loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'players': players.map((e) => e.toJson()).toList(),
        'teams': teams.map((e) => e.toJson()).toList(),
        'matches': matches.map((e) => e.toJson()).toList(),
        'tournaments': tournaments.map((e) => e.toJson()).toList(),
        'ownerName': ownerName,
        'ownerPhone': ownerPhone,
        'clubCode': clubCode,
        'lastSyncAt': lastSyncAt,
        'themeMode': themeMode == ThemeMode.light
            ? 'light'
            : themeMode == ThemeMode.system
                ? 'system'
                : 'dark',
      };

  String exportJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  Future<bool> importJson(String raw) async {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      players.clear();
      teams.clear();
      matches.clear();
      tournaments.clear();
      for (final e in (map['players'] as List? ?? <dynamic>[])) {
        players.add(Player.fromJson(Map<String, dynamic>.from(e as Map)));
      }
      for (final e in (map['teams'] as List? ?? <dynamic>[])) {
        teams.add(Team.fromJson(Map<String, dynamic>.from(e as Map)));
      }
      for (final e in (map['matches'] as List? ?? <dynamic>[])) {
        final m = Match.fromJson(Map<String, dynamic>.from(e as Map));
        m.normalizeTeams();
        matches.add(m);
      }
      for (final e in (map['tournaments'] as List? ?? <dynamic>[])) {
        tournaments.add(Tournament.fromJson(Map<String, dynamic>.from(e as Map)));
      }
      ownerName = (map['ownerName'] ?? '').toString();
      ownerPhone = (map['ownerPhone'] ?? '').toString();
      clubCode = (map['clubCode'] ?? '').toString();
      lastSyncAt = map['lastSyncAt'] is int ? map['lastSyncAt'] as int : 0;
      await _saveNow();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearAll() async {
    players.clear();
    teams.clear();
    matches.clear();
    tournaments.clear();
    await _saveNow();
    notifyListeners();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      _saveNow();
    });
  }

  Future<void> _saveNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(toJson()));
    } catch (_) {
      // Ignore storage failures; data stays in memory for this session.
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}

class TournamentRow {
  final String teamId;
  final String name;
  int played = 0;
  int won = 0;
  int lost = 0;
  int tied = 0;
  int runsFor = 0;
  int runsAgainst = 0;
  int oversFaced = 0;
  int oversBowled = 0;

  TournamentRow({required this.teamId, required this.name});

  int get points => won * 2 + tied;

  double get nrr {
    final forRate = oversFaced == 0 ? 0.0 : runsFor * 6 / oversFaced;
    final againstRate = oversBowled == 0 ? 0.0 : runsAgainst * 6 / oversBowled;
    return forRate - againstRate;
  }
}
