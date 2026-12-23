import 'dart:math';

/// Generates a reasonably unique id without needing a uuid package.
String makeId([String prefix = '']) {
  final r = Random();
  final ts = DateTime.now().microsecondsSinceEpoch;
  return '$prefix${ts}_${r.nextInt(100000).toString().padLeft(5, '0')}';
}

const List<String> kPlayerRoles = <String>[
  'Batter',
  'Bowler',
  'All-rounder',
  'Wicket-keeper',
];

const List<String> kFormats = <String>[
  'Gully',
  'Tape Ball',
  'Tennis Ball',
  'Rubber Ball',
  'Hard Ball',
  'Box Cricket',
  'Indoor',
  'Practice',
  'Friendly',
  'T20',
  'T10',
  'ODI',
  'Test',
  'The Hundred',
  'Custom',
];

const List<String> kBallTypes = <String>[
  'Tennis',
  'Tape',
  'Rubber',
  'Leather',
  'Soft',
  'Other',
];

const List<String> kPitchTypes = <String>[
  'Cement',
  'Matting',
  'Turf',
  'Astro',
  'Rough',
  'Other',
];

const List<String> kWicketTypes = <String>[
  'Bowled',
  'Caught',
  'LBW',
  'Run Out',
  'Stumped',
  'Hit Wicket',
  'Retired Out',
  'Retired Hurt',
  'Obstructing the Field',
  'Timed Out',
  'Hit the Ball Twice',
  'Handled the Ball',
];

/// Wicket types where the bowler is credited with the dismissal.
const List<String> kBowlerCreditedWickets = <String>[
  'Bowled',
  'Caught',
  'LBW',
  'Stumped',
  'Hit Wicket',
];

/// Wicket types where a fielder can be credited.
const List<String> kFielderWickets = <String>[
  'Caught',
  'Run Out',
  'Stumped',
];

const List<String> kExtraTypes = <String>[
  'none',
  'wide',
  'noball',
  'bye',
  'legbye',
  'penalty',
];

const List<String> kTeamEmojis = <String>[
  '🏏', '🔥', '⚡', '🦁', '🐯', '🦅', '🐉', '👑', '💎', '🚀', '⭐', '🌪️',
  '🐘', '🦈', '🐺', '🎯', '🛡️', '⚔️', '🏆', '💪',
];

class Player {
  String id;
  String name;
  String role;
  String teamId;
  String phone;
  String notes;
  bool isActive;

  Player({
    String? id,
    required this.name,
    this.role = 'Batter',
    this.teamId = '',
    this.phone = '',
    this.notes = '',
    this.isActive = true,
  }) : id = id ?? makeId('p');

  String get shortName {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return name;
    if (parts.length == 1) return parts.first;
    return '${parts.first} ${parts.last.substring(0, 1)}.';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'role': role,
        'teamId': teamId,
        'phone': phone,
        'notes': notes,
        'isActive': isActive,
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id']?.toString() ?? makeId('p'),
        name: (j['name'] ?? '').toString(),
        role: (j['role'] ?? 'Batter').toString(),
        teamId: (j['teamId'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        isActive: j['isActive'] is bool ? j['isActive'] as bool : true,
      );
}

class Team {
  String id;
  String name;
  String shortName;
  String emoji;
  int colorIndex;
  List<String> playerIds;
  String captainId;
  String viceCaptainId;
  String keeperId;
  String notes;

  Team({
    String? id,
    required this.name,
    String? shortName,
    this.emoji = '🏏',
    this.colorIndex = 0,
    List<String>? playerIds,
    this.captainId = '',
    this.viceCaptainId = '',
    this.keeperId = '',
    this.notes = '',
  })  : id = id ?? makeId('t'),
        shortName = shortName ?? autoShort(name),
        playerIds = playerIds ?? <String>[];

  static String autoShort(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return 'TEAM';
    final words = clean.split(RegExp(r'\s+'));
    if (words.length >= 2) {
      return (words[0].substring(0, 1) + words[1].substring(0, 1)).toUpperCase();
    }
    return clean.length <= 4
        ? clean.toUpperCase()
        : clean.substring(0, 3).toUpperCase();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'shortName': shortName,
        'emoji': emoji,
        'colorIndex': colorIndex,
        'playerIds': playerIds,
        'captainId': captainId,
        'viceCaptainId': viceCaptainId,
        'keeperId': keeperId,
        'notes': notes,
      };

  factory Team.fromJson(Map<String, dynamic> j) => Team(
        id: j['id']?.toString() ?? makeId('t'),
        name: (j['name'] ?? 'Team').toString(),
        shortName: (j['shortName'] ?? '').toString().isEmpty
            ? null
            : j['shortName'].toString(),
        emoji: (j['emoji'] ?? '🏏').toString(),
        colorIndex: j['colorIndex'] is int ? j['colorIndex'] as int : 0,
        playerIds: (j['playerIds'] is List)
            ? (j['playerIds'] as List).map((e) => e.toString()).toList()
            : <String>[],
        captainId: (j['captainId'] ?? '').toString(),
        viceCaptainId: (j['viceCaptainId'] ?? '').toString(),
        keeperId: (j['keeperId'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
      );
}

/// Every field here is optional. Defaults are chosen so that a match can be
/// started by typing just two team names.
class MatchSettings {
  int teamSize; // 0 = derive from squad length
  int oversPerInnings; // 0 = unlimited
  int ballsPerOver;
  int wicketLimit; // 0 = teamSize - 1
  String format;
  String ballType;
  String pitchType;
  String ground;
  int boundaryDistance;
  String matchDate;
  String matchTime;
  String umpire;
  String scorer;
  String officials;
  String weather;
  String privacy; // 'Private' | 'Public'
  bool freeHitEnabled;
  bool lastBatterStands;
  bool retiredHurtReturns;
  int maxOversPerBowler; // 0 = no limit
  int wideRuns;
  int noBallRuns;
  bool superOverEnabled;

  MatchSettings({
    this.teamSize = 0,
    this.oversPerInnings = 0,
    this.ballsPerOver = 6,
    this.wicketLimit = 0,
    this.format = 'Gully',
    this.ballType = '',
    this.pitchType = '',
    this.ground = '',
    this.boundaryDistance = 0,
    this.matchDate = '',
    this.matchTime = '',
    this.umpire = '',
    this.scorer = '',
    this.officials = '',
    this.weather = '',
    this.privacy = 'Private',
    this.freeHitEnabled = true,
    this.lastBatterStands = true,
    this.retiredHurtReturns = true,
    this.maxOversPerBowler = 0,
    this.wideRuns = 1,
    this.noBallRuns = 1,
    this.superOverEnabled = false,
  });

  MatchSettings copy() => MatchSettings.fromJson(toJson());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'teamSize': teamSize,
        'oversPerInnings': oversPerInnings,
        'ballsPerOver': ballsPerOver,
        'wicketLimit': wicketLimit,
        'format': format,
        'ballType': ballType,
        'pitchType': pitchType,
        'ground': ground,
        'boundaryDistance': boundaryDistance,
        'matchDate': matchDate,
        'matchTime': matchTime,
        'umpire': umpire,
        'scorer': scorer,
        'officials': officials,
        'weather': weather,
        'privacy': privacy,
        'freeHitEnabled': freeHitEnabled,
        'lastBatterStands': lastBatterStands,
        'retiredHurtReturns': retiredHurtReturns,
        'maxOversPerBowler': maxOversPerBowler,
        'wideRuns': wideRuns,
        'noBallRuns': noBallRuns,
        'superOverEnabled': superOverEnabled,
      };

  factory MatchSettings.fromJson(Map<String, dynamic> j) {
    int asInt(String k, int d) {
      final v = j[k];
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? d;
      return d;
    }

    String asStr(String k, String d) =>
        j[k] == null ? d : j[k].toString();

    bool asBool(String k, bool d) =>
        j[k] is bool ? j[k] as bool : d;

    return MatchSettings(
      teamSize: asInt('teamSize', 0),
      oversPerInnings: asInt('oversPerInnings', 0),
      ballsPerOver: asInt('ballsPerOver', 6),
      wicketLimit: asInt('wicketLimit', 0),
      format: asStr('format', 'Gully'),
      ballType: asStr('ballType', ''),
      pitchType: asStr('pitchType', ''),
      ground: asStr('ground', ''),
      boundaryDistance: asInt('boundaryDistance', 0),
      matchDate: asStr('matchDate', ''),
      matchTime: asStr('matchTime', ''),
      umpire: asStr('umpire', ''),
      scorer: asStr('scorer', ''),
      officials: asStr('officials', ''),
      weather: asStr('weather', ''),
      privacy: asStr('privacy', 'Private'),
      freeHitEnabled: asBool('freeHitEnabled', true),
      lastBatterStands: asBool('lastBatterStands', true),
      retiredHurtReturns: asBool('retiredHurtReturns', true),
      maxOversPerBowler: asInt('maxOversPerBowler', 0),
      wideRuns: asInt('wideRuns', 1),
      noBallRuns: asInt('noBallRuns', 1),
      superOverEnabled: asBool('superOverEnabled', false),
    );
  }
}

class BallEvent {
  int runsBat;
  String extraType; // none | wide | noball | bye | legbye | penalty
  int extraRuns;
  bool isWicket;
  String wicketType;
  String dismissedId;
  String fielderId;
  String bowlerId;
  String strikerId;
  String nonStrikerId;
  bool freeHit;
  bool countsAsBall;
  bool isDeadBall;
  int shotAngle; // -1 = not recorded, else 0..359 degrees
  String shotLength; // '', 'short', 'good', 'full', 'yorker'
  String note;

  BallEvent({
    this.runsBat = 0,
    this.extraType = 'none',
    this.extraRuns = 0,
    this.isWicket = false,
    this.wicketType = '',
    this.dismissedId = '',
    this.fielderId = '',
    this.bowlerId = '',
    this.strikerId = '',
    this.nonStrikerId = '',
    this.freeHit = false,
    this.countsAsBall = true,
    this.isDeadBall = false,
    this.shotAngle = -1,
    this.shotLength = '',
    this.note = '',
  });

  bool get isLegalDelivery =>
      countsAsBall &&
      !isDeadBall &&
      extraType != 'wide' &&
      extraType != 'noball' &&
      extraType != 'penalty';

  int get totalRuns => runsBat + extraRuns;

  /// Runs credited to the batter.
  int get batterRuns =>
      (extraType == 'bye' || extraType == 'legbye' || extraType == 'penalty')
          ? 0
          : runsBat;

  /// Runs charged against the bowler.
  int get bowlerRuns {
    if (extraType == 'bye' || extraType == 'legbye' || extraType == 'penalty') {
      return 0;
    }
    return totalRuns;
  }

  /// Runs that decide strike rotation.
  int get rotationRuns {
    if (extraType == 'penalty') return 0;
    if (extraType == 'bye' || extraType == 'legbye') return extraRuns;
    if (extraType == 'wide') return extraRuns > 1 ? extraRuns - 1 : 0;
    return runsBat;
  }

  String get label {
    if (isWicket && wicketType == 'Retired Hurt') return 'RH';
    if (extraType == 'wide') return totalRuns > 1 ? 'Wd+${totalRuns - 1}' : 'Wd';
    if (extraType == 'noball') {
      if (runsBat > 0) return 'Nb+$runsBat';
      return 'Nb';
    }
    if (extraType == 'bye') return '${extraRuns}B';
    if (extraType == 'legbye') return '${extraRuns}Lb';
    if (extraType == 'penalty') return '${extraRuns}P';
    if (isDeadBall) return 'DB';
    if (isWicket) return 'W';
    return runsBat.toString();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'runsBat': runsBat,
        'extraType': extraType,
        'extraRuns': extraRuns,
        'isWicket': isWicket,
        'wicketType': wicketType,
        'dismissedId': dismissedId,
        'fielderId': fielderId,
        'bowlerId': bowlerId,
        'strikerId': strikerId,
        'nonStrikerId': nonStrikerId,
        'freeHit': freeHit,
        'countsAsBall': countsAsBall,
        'isDeadBall': isDeadBall,
        'shotAngle': shotAngle,
        'shotLength': shotLength,
        'note': note,
      };

  factory BallEvent.fromJson(Map<String, dynamic> j) {
    int asInt(String k, int d) {
      final v = j[k];
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? d;
      return d;
    }

    return BallEvent(
      runsBat: asInt('runsBat', 0),
      extraType: (j['extraType'] ?? 'none').toString(),
      extraRuns: asInt('extraRuns', 0),
      isWicket: j['isWicket'] == true,
      wicketType: (j['wicketType'] ?? '').toString(),
      dismissedId: (j['dismissedId'] ?? '').toString(),
      fielderId: (j['fielderId'] ?? '').toString(),
      bowlerId: (j['bowlerId'] ?? '').toString(),
      strikerId: (j['strikerId'] ?? '').toString(),
      nonStrikerId: (j['nonStrikerId'] ?? '').toString(),
      freeHit: j['freeHit'] == true,
      countsAsBall: j['countsAsBall'] is bool ? j['countsAsBall'] as bool : true,
      isDeadBall: j['isDeadBall'] == true,
      shotAngle: asInt('shotAngle', -1),
      shotLength: (j['shotLength'] ?? '').toString(),
      note: (j['note'] ?? '').toString(),
    );
  }
}

class Innings {
  int index;
  String battingTeamId;
  String bowlingTeamId;
  List<BallEvent> balls;
  String strikerId;
  String nonStrikerId;
  String bowlerId;
  List<String> battingOrder;
  List<String> bowlingOrder;
  bool isComplete;

  Innings({
    required this.index,
    required this.battingTeamId,
    required this.bowlingTeamId,
    List<BallEvent>? balls,
    this.strikerId = '',
    this.nonStrikerId = '',
    this.bowlerId = '',
    List<String>? battingOrder,
    List<String>? bowlingOrder,
    this.isComplete = false,
  })  : balls = balls ?? <BallEvent>[],
        battingOrder = battingOrder ?? <String>[],
        bowlingOrder = bowlingOrder ?? <String>[];

  Map<String, dynamic> toJson() => <String, dynamic>{
        'index': index,
        'battingTeamId': battingTeamId,
        'bowlingTeamId': bowlingTeamId,
        'balls': balls.map((b) => b.toJson()).toList(),
        'strikerId': strikerId,
        'nonStrikerId': nonStrikerId,
        'bowlerId': bowlerId,
        'battingOrder': battingOrder,
        'bowlingOrder': bowlingOrder,
        'isComplete': isComplete,
      };

  factory Innings.fromJson(Map<String, dynamic> j) => Innings(
        index: j['index'] is int ? j['index'] as int : 0,
        battingTeamId: (j['battingTeamId'] ?? '').toString(),
        bowlingTeamId: (j['bowlingTeamId'] ?? '').toString(),
        balls: (j['balls'] is List)
            ? (j['balls'] as List)
                .map((e) => BallEvent.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList()
            : <BallEvent>[],
        strikerId: (j['strikerId'] ?? '').toString(),
        nonStrikerId: (j['nonStrikerId'] ?? '').toString(),
        bowlerId: (j['bowlerId'] ?? '').toString(),
        battingOrder: (j['battingOrder'] is List)
            ? (j['battingOrder'] as List).map((e) => e.toString()).toList()
            : <String>[],
        bowlingOrder: (j['bowlingOrder'] is List)
            ? (j['bowlingOrder'] as List).map((e) => e.toString()).toList()
            : <String>[],
        isComplete: j['isComplete'] == true,
      );
}

class Match {
  String id;
  String name;
  String teamAId;
  String teamBId;
  String teamAName;
  String teamBName;
  List<String> teamAPlayers;
  List<String> teamBPlayers;
  MatchSettings settings;
  String status; // upcoming | live | completed | abandoned
  String tossWinnerId;
  String tossDecision; // Bat | Bowl | ''
  List<Innings> innings;
  String resultText;
  String tournamentId;
  String notes;
  int createdAt;
  int updatedAt;

  Match({
    String? id,
    this.name = '',
    this.teamAId = '',
    this.teamBId = '',
    this.teamAName = 'Team A',
    this.teamBName = 'Team B',
    List<String>? teamAPlayers,
    List<String>? teamBPlayers,
    MatchSettings? settings,
    this.status = 'upcoming',
    this.tossWinnerId = '',
    this.tossDecision = '',
    List<Innings>? innings,
    this.resultText = '',
    this.tournamentId = '',
    this.notes = '',
    int? createdAt,
    int? updatedAt,
  })  : id = id ?? makeId('m'),
        teamAPlayers = teamAPlayers ?? <String>[],
        teamBPlayers = teamBPlayers ?? <String>[],
        settings = settings ?? MatchSettings(),
        innings = innings ?? <Innings>[],
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  String get displayName =>
      name.trim().isNotEmpty ? name.trim() : '$teamAName vs $teamBName';

  /// Matches made by typing team names used to end up with empty team ids.
  /// Every "which squad is this?" check then matched the wrong team, so the
  /// bowler picker offered the batting side. Give such matches stable ids and
  /// repair their innings once, on load.
  void normalizeTeams() {
    final aWasEmpty = teamAId.trim().isEmpty;
    final bWasEmpty = teamBId.trim().isEmpty;
    if (aWasEmpty) teamAId = '${id}_A';
    if (bWasEmpty) teamBId = '${id}_B';
    if (!aWasEmpty && !bWasEmpty) return;
    for (final inn in innings) {
      if (inn.battingTeamId.trim().isNotEmpty) continue;
      final openedForA = inn.battingOrder.isNotEmpty &&
          teamAPlayers.contains(inn.battingOrder.first);
      inn.battingTeamId = openedForA ? teamAId : teamBId;
      inn.bowlingTeamId = openedForA ? teamBId : teamAId;
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'teamAId': teamAId,
        'teamBId': teamBId,
        'teamAName': teamAName,
        'teamBName': teamBName,
        'teamAPlayers': teamAPlayers,
        'teamBPlayers': teamBPlayers,
        'settings': settings.toJson(),
        'status': status,
        'tossWinnerId': tossWinnerId,
        'tossDecision': tossDecision,
        'innings': innings.map((i) => i.toJson()).toList(),
        'resultText': resultText,
        'tournamentId': tournamentId,
        'notes': notes,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory Match.fromJson(Map<String, dynamic> j) => Match(
        id: j['id']?.toString() ?? makeId('m'),
        name: (j['name'] ?? '').toString(),
        teamAId: (j['teamAId'] ?? '').toString(),
        teamBId: (j['teamBId'] ?? '').toString(),
        teamAName: (j['teamAName'] ?? 'Team A').toString(),
        teamBName: (j['teamBName'] ?? 'Team B').toString(),
        teamAPlayers: (j['teamAPlayers'] is List)
            ? (j['teamAPlayers'] as List).map((e) => e.toString()).toList()
            : <String>[],
        teamBPlayers: (j['teamBPlayers'] is List)
            ? (j['teamBPlayers'] as List).map((e) => e.toString()).toList()
            : <String>[],
        settings: j['settings'] is Map
            ? MatchSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map))
            : MatchSettings(),
        status: (j['status'] ?? 'upcoming').toString(),
        tossWinnerId: (j['tossWinnerId'] ?? '').toString(),
        tossDecision: (j['tossDecision'] ?? '').toString(),
        innings: (j['innings'] is List)
            ? (j['innings'] as List)
                .map((e) => Innings.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList()
            : <Innings>[],
        resultText: (j['resultText'] ?? '').toString(),
        tournamentId: (j['tournamentId'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        createdAt: j['createdAt'] is int ? j['createdAt'] as int : null,
        updatedAt: j['updatedAt'] is int ? j['updatedAt'] as int : null,
      );
}

class Tournament {
  String id;
  String name;
  String format; // League | Knockout | League + Knockout
  List<String> teamIds;
  String startDate;
  String notes;
  bool completed;
  int createdAt;

  Tournament({
    String? id,
    required this.name,
    this.format = 'League',
    List<String>? teamIds,
    this.startDate = '',
    this.notes = '',
    this.completed = false,
    int? createdAt,
  })  : id = id ?? makeId('tr'),
        teamIds = teamIds ?? <String>[],
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'format': format,
        'teamIds': teamIds,
        'startDate': startDate,
        'notes': notes,
        'completed': completed,
        'createdAt': createdAt,
      };

  factory Tournament.fromJson(Map<String, dynamic> j) => Tournament(
        id: j['id']?.toString() ?? makeId('tr'),
        name: (j['name'] ?? 'Tournament').toString(),
        format: (j['format'] ?? 'League').toString(),
        teamIds: (j['teamIds'] is List)
            ? (j['teamIds'] as List).map((e) => e.toString()).toList()
            : <String>[],
        startDate: (j['startDate'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        completed: j['completed'] == true,
        createdAt: j['createdAt'] is int ? j['createdAt'] as int : null,
      );
}
