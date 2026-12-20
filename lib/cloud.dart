import 'dart:convert';

import 'package:http/http.dart' as http;

import 'store.dart';

class CloudPlayer {
  final String id;
  final String name;
  final String team;
  final int matches;
  final int runs;
  final int balls;
  final int fours;
  final int sixes;
  final int wickets;
  final int ballsBowled;
  final int runsConceded;
  final int catches;
  final int updatedAt;

  CloudPlayer({
    required this.id,
    required this.name,
    required this.team,
    required this.matches,
    required this.runs,
    required this.balls,
    required this.fours,
    required this.sixes,
    required this.wickets,
    required this.ballsBowled,
    required this.runsConceded,
    required this.catches,
    required this.updatedAt,
  });

  double get strikeRate => balls == 0 ? 0 : runs * 100 / balls;
  double get economy => ballsBowled == 0 ? 0 : runsConceded * 6 / ballsBowled;

  factory CloudPlayer.fromJson(Map<String, dynamic> j) {
    int n(String k) {
      final v = j[k];
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('$v') ?? 0;
    }

    return CloudPlayer(
      id: (j['player_id'] ?? '').toString(),
      name: (j['name'] ?? 'Player').toString(),
      team: (j['team'] ?? '').toString(),
      matches: n('matches'),
      runs: n('runs'),
      balls: n('balls'),
      fours: n('fours'),
      sixes: n('sixes'),
      wickets: n('wickets'),
      ballsBowled: n('balls_bowled'),
      runsConceded: n('runs_conceded'),
      catches: n('catches'),
      updatedAt: n('updated_at'),
    );
  }
}

class CloudException implements Exception {
  final String message;
  CloudException(this.message);
  @override
  String toString() => message;
}

class CloudService {
  /// Free Cloudflare Worker + D1 backend for this app.
  static const String baseUrl =
      'https://cricket-scorebook-api.aryansjha14.workers.dev';

  static String normalizeClub(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static Future<Map<String, dynamic>> _get(String path) async {
    final res = await http
        .get(Uri.parse('$baseUrl$path'))
        .timeout(const Duration(seconds: 20));
    return _decode(res);
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: <String, String>{'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 25));
    return _decode(res);
  }

  static Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw CloudException('Server did not return valid data (${res.statusCode})');
    }
    if (res.statusCode >= 400 || data['ok'] != true) {
      throw CloudException(
        (data['error'] ?? 'Server error ${res.statusCode}').toString(),
      );
    }
    return data;
  }

  static Future<bool> ping() async {
    try {
      final data = await _get('/v1/ping');
      return data['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Builds the payload the worker expects from local career records.
  static List<Map<String, dynamic>> payloadFrom(AppState state) {
    final out = <Map<String, dynamic>>[];
    for (final p in state.players) {
      final c = state.career(p.id);
      final team = state.team(p.teamId);
      out.add(<String, dynamic>{
        'id': p.id,
        'name': p.name,
        'team': team?.name ?? '',
        'matches': c.matches,
        'runs': c.runs,
        'balls': c.balls,
        'fours': c.fours,
        'sixes': c.sixes,
        'wickets': c.wickets,
        'ballsBowled': c.ballsBowled,
        'runsConceded': c.runsConceded,
        'catches': c.catches + c.runOuts + c.stumpings,
      });
    }
    return out;
  }

  static Future<int> publish(
    String club,
    List<Map<String, dynamic>> players, {
    List<String> remove = const <String>[],
  }) async {
    if (players.isEmpty && remove.isEmpty) {
      throw CloudException('No player stats to publish yet');
    }
    final data = await _post('/v1/sync', <String, dynamic>{
      'club': normalizeClub(club),
      'players': players,
      'remove': remove,
    });
    final synced = data['synced'];
    return synced is int ? synced : players.length;
  }

  /// Creates a brand new club. Throws if the code is already taken.
  static Future<String> createClub(String club, String name) async {
    final data = await _post('/v1/club/create', <String, dynamic>{
      'club': normalizeClub(club),
      'name': name,
    });
    return (data['club'] ?? normalizeClub(club)).toString();
  }

  static Future<bool> clubExists(String club) async {
    final data = await _get(
      '/v1/club/exists?club=${Uri.encodeComponent(normalizeClub(club))}',
    );
    return data['exists'] == true;
  }

  static Future<List<CloudPlayer>> leaderboard(String club) async {
    final data = await _get(
      '/v1/leaderboard?club=${Uri.encodeComponent(normalizeClub(club))}',
    );
    final list = (data['players'] as List? ?? <dynamic>[]);
    return list
        .map((e) => CloudPlayer.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
