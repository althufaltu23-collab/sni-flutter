import 'models.dart';

class BatterStat {
  final String id;
  int runs = 0;
  int balls = 0;
  int fours = 0;
  int sixes = 0;
  int dots = 0;
  bool isOut = false;
  bool retiredHurt = false;
  bool batted = false;
  String howOut = '';
  String fielderId = '';
  String bowlerId = '';
  int order = 0;

  BatterStat(this.id);

  double get strikeRate => balls == 0 ? 0 : (runs * 100) / balls;
}

class BowlerStat {
  final String id;
  int balls = 0;
  int runs = 0;
  int wickets = 0;
  int wides = 0;
  int noBalls = 0;
  int dots = 0;
  int maidens = 0;
  bool bowled = false;

  BowlerStat(this.id);

  String oversText(int ballsPerOver) =>
      '${balls ~/ ballsPerOver}.${balls % ballsPerOver}';

  double get economy => balls == 0 ? 0 : (runs * (6 / balls));
}

class FowEntry {
  final int score;
  final int wicket;
  final String batterId;
  final String howOut;
  final String oversText;

  FowEntry(this.score, this.wicket, this.batterId, this.howOut, this.oversText);
}

class InningsStats {
  final String battingTeamId;
  final String bowlingTeamId;
  final int ballsPerOver;

  int runs = 0;
  int wickets = 0;
  int legalBalls = 0;
  int batRuns = 0;
  int wides = 0;
  int noBalls = 0;
  int byes = 0;
  int legByes = 0;
  int penalties = 0;
  int dots = 0;
  int fours = 0;
  int sixes = 0;

  final Map<String, BatterStat> batters = <String, BatterStat>{};
  final Map<String, BowlerStat> bowlers = <String, BowlerStat>{};
  final List<FowEntry> fow = <FowEntry>[];
  final List<int> overRuns = <int>[];
  final List<int> overWickets = <int>[];
  final List<int> worm = <int>[];

  InningsStats({
    required this.battingTeamId,
    required this.bowlingTeamId,
    this.ballsPerOver = 6,
  });

  int get overs => legalBalls ~/ ballsPerOver;
  int get ballsInOver => legalBalls % ballsPerOver;
  String get oversText => '$overs.$ballsInOver';
  int get extrasTotal => wides + noBalls + byes + legByes + penalties;
  double get runRate => legalBalls == 0 ? 0 : runs * 6 / legalBalls;

  BatterStat batter(String id) =>
      batters.putIfAbsent(id, () => BatterStat(id));

  BowlerStat bowler(String id) =>
      bowlers.putIfAbsent(id, () => BowlerStat(id));

  static InningsStats compute(Innings inn, MatchSettings settings) {
    final stats = InningsStats(
      battingTeamId: inn.battingTeamId,
      bowlingTeamId: inn.bowlingTeamId,
      ballsPerOver: settings.ballsPerOver <= 0 ? 6 : settings.ballsPerOver,
    );

    for (final pid in inn.battingOrder) {
      final b = stats.batter(pid);
      b.batted = true;
    }
    for (var i = 0; i < inn.battingOrder.length; i++) {
      stats.batter(inn.battingOrder[i]).order = i;
    }
    for (final pid in inn.bowlingOrder) {
      stats.bowler(pid).bowled = true;
    }

    final overBowlerRuns = <int, int>{};
    final overBowlerBalls = <int, int>{};

    for (final ball in inn.balls) {
      final overIndex = stats.legalBalls ~/ stats.ballsPerOver;
      while (stats.overRuns.length <= overIndex) {
        stats.overRuns.add(0);
        stats.overWickets.add(0);
      }

      stats.runs += ball.totalRuns;
      stats.overRuns[overIndex] += ball.totalRuns;
      if (ball.totalRuns == 0 && ball.isLegalDelivery) stats.dots++;
      stats.batRuns += ball.batterRuns;

      if (ball.extraType == 'wide') {
        stats.wides += ball.extraRuns + ball.runsBat;
      } else if (ball.extraType == 'noball') {
        stats.noBalls += ball.extraRuns;
      } else if (ball.extraType == 'bye') {
        stats.byes += ball.extraRuns;
      } else if (ball.extraType == 'legbye') {
        stats.legByes += ball.extraRuns;
      } else if (ball.extraType == 'penalty') {
        stats.penalties += ball.extraRuns;
      }

      if (ball.batterRuns == 4) stats.fours++;
      if (ball.batterRuns == 6) stats.sixes++;

      // Batter card
      final bat = stats.batter(ball.strikerId);
      bat.batted = true;
      if (ball.extraType != 'wide' && ball.extraType != 'penalty') {
        bat.balls++;
        if (ball.batterRuns == 0 && !ball.isWicket) bat.dots++;
      }
      bat.runs += ball.batterRuns;
      if (ball.batterRuns == 4) bat.fours++;
      if (ball.batterRuns == 6) bat.sixes++;

      // Bowler card
      final bowl = stats.bowler(ball.bowlerId);
      bowl.bowled = true;
      bowl.runs += ball.bowlerRuns;
      overBowlerRuns[overIndex] =
          (overBowlerRuns[overIndex] ?? 0) + ball.bowlerRuns;
      if (ball.extraType == 'wide') bowl.wides += ball.extraRuns + ball.runsBat;
      if (ball.extraType == 'noball') bowl.noBalls += ball.extraRuns;
      if (ball.bowlerRuns == 0 && ball.isLegalDelivery) bowl.dots++;

      if (ball.isLegalDelivery) {
        stats.legalBalls++;
        bowl.balls++;
        overBowlerBalls[overIndex] = (overBowlerBalls[overIndex] ?? 0) + 1;
      }

      if (ball.isWicket) {
        final dismissed = stats.batter(ball.dismissedId);
        dismissed.batted = true;
        if (ball.wicketType == 'Retired Hurt') {
          dismissed.retiredHurt = true;
        } else {
          dismissed.isOut = true;
          dismissed.howOut = ball.wicketType;
          dismissed.fielderId = ball.fielderId;
          dismissed.bowlerId = ball.bowlerId;
          stats.wickets++;
          stats.overWickets[overIndex] += 1;
          if (kBowlerCreditedWickets.contains(ball.wicketType)) {
            bowl.wickets++;
          }
          stats.fow.add(FowEntry(
            stats.runs,
            stats.wickets,
            ball.dismissedId,
            ball.wicketType,
            '${stats.legalBalls ~/ stats.ballsPerOver}.${stats.legalBalls % stats.ballsPerOver}',
          ));
        }
      }

      if (ball.isLegalDelivery &&
          stats.legalBalls % stats.ballsPerOver == 0) {
        final done = stats.legalBalls ~/ stats.ballsPerOver - 1;
        final runsInOver = overBowlerRuns[done] ?? 0;
        final ballsInOver = overBowlerBalls[done] ?? 0;
        if (runsInOver == 0 && ballsInOver >= stats.ballsPerOver) {
          bowl.maidens++;
        }
      }
    }

    var cumulative = 0;
    for (final r in stats.overRuns) {
      cumulative += r;
      stats.worm.add(cumulative);
    }

    return stats;
  }
}

class MatchEngine {
  /// Total wickets that end an innings for the given squad size.
  static int wicketLimit(Match match, int squadSize) {
    final s = match.settings;
    if (s.wicketLimit > 0) return s.wicketLimit;
    final size = s.teamSize > 0 ? s.teamSize : squadSize;
    if (size <= 1) return 1;
    return size - 1;
  }

  static int ballsLimit(Match match) {
    final s = match.settings;
    if (s.oversPerInnings <= 0) return 0;
    final bpo = s.ballsPerOver <= 0 ? 6 : s.ballsPerOver;
    return s.oversPerInnings * bpo;
  }

  static int squadSize(Match match, String teamId) {
    if (teamId == match.teamAId) return match.teamAPlayers.length;
    if (teamId == match.teamBId) return match.teamBPlayers.length;
    // Safety net for older saved matches with blank team ids.
    return match.teamAPlayers.length > match.teamBPlayers.length
        ? match.teamAPlayers.length
        : match.teamBPlayers.length;
  }

  static Innings? currentInnings(Match match) {
    if (match.innings.isEmpty) return null;
    return match.innings.last;
  }

  static InningsStats? statsFor(Match match, int index) {
    if (index < 0 || index >= match.innings.length) return null;
    return InningsStats.compute(match.innings[index], match.settings);
  }

  /// True when the innings has reached its natural end.
  static bool isInningsComplete(
    Match match,
    Innings inn, {
    int? target,
  }) {
    final st = InningsStats.compute(inn, match.settings);
    final size = squadSize(match, inn.battingTeamId);
    final limit = wicketLimit(match, size);
    if (st.wickets >= limit) return true;

    final bl = ballsLimit(match);
    if (bl > 0 && st.legalBalls >= bl) return true;

    if (target != null && st.runs >= target) return true;

    if (inn.isComplete) return true;
    return false;
  }

  static int? targetFor(Match match, Innings inn) {
    final idx = match.innings.indexOf(inn);
    if (idx <= 0) return null;
    final prev = InningsStats.compute(match.innings[idx - 1], match.settings);
    return prev.runs + 1;
  }

  static void startInnings(
    Match match, {
    required String battingTeamId,
    required String bowlingTeamId,
    required String strikerId,
    required String nonStrikerId,
    required String bowlerId,
  }) {
    final inn = Innings(
      index: match.innings.length,
      battingTeamId: battingTeamId,
      bowlingTeamId: bowlingTeamId,
      strikerId: strikerId,
      nonStrikerId: nonStrikerId,
      bowlerId: bowlerId,
      battingOrder: <String>[strikerId, nonStrikerId],
      bowlingOrder: <String>[bowlerId],
    );
    match.innings.add(inn);
    match.status = 'live';
    match.updatedAt = DateTime.now().millisecondsSinceEpoch;
  }

  static void addBall(Match match, Innings inn, BallEvent ball) {
    ball.strikerId = inn.strikerId;
    ball.nonStrikerId = inn.nonStrikerId;
    ball.bowlerId = inn.bowlerId;
    inn.balls.add(ball);

    final dismissed = ball.dismissedId;
    if (ball.isWicket && dismissed.isNotEmpty) {
      if (inn.strikerId == dismissed) {
        inn.strikerId = '';
      } else if (inn.nonStrikerId == dismissed) {
        inn.nonStrikerId = '';
      }
    }

    final needSwap = ball.rotationRuns.isOdd;
    if (needSwap && inn.strikerId.isNotEmpty && inn.nonStrikerId.isNotEmpty) {
      final tmp = inn.strikerId;
      inn.strikerId = inn.nonStrikerId;
      inn.nonStrikerId = tmp;
    }

    if (ball.isLegalDelivery) {
      final st = InningsStats.compute(inn, match.settings);
      if (st.legalBalls % (match.settings.ballsPerOver <= 0
              ? 6
              : match.settings.ballsPerOver) ==
          0) {
        if (inn.strikerId.isNotEmpty && inn.nonStrikerId.isNotEmpty) {
          final tmp = inn.strikerId;
          inn.strikerId = inn.nonStrikerId;
          inn.nonStrikerId = tmp;
        }
        inn.bowlerId = '';
      }
    }

    match.updatedAt = DateTime.now().millisecondsSinceEpoch;
  }

  static bool undoLastBall(Match match, Innings inn) {
    if (inn.balls.isEmpty) return false;
    final last = inn.balls.removeLast();
    inn.strikerId = last.strikerId;
    inn.nonStrikerId = last.nonStrikerId;
    inn.bowlerId = last.bowlerId;
    if (!inn.bowlingOrder.contains(last.bowlerId)) {
      inn.bowlingOrder.add(last.bowlerId);
    }
    inn.isComplete = false;
    match.updatedAt = DateTime.now().millisecondsSinceEpoch;
    return true;
  }

  /// Runs still needed, or null when the innings is the first one.
  static int? runsNeeded(Match match) {
    final inn = currentInnings(match);
    if (inn == null) return null;
    final target = targetFor(match, inn);
    if (target == null) return null;
    final st = InningsStats.compute(inn, match.settings);
    final need = target - st.runs;
    return need < 0 ? 0 : need;
  }

  static int? ballsRemaining(Match match) {
    final inn = currentInnings(match);
    if (inn == null) return null;
    final bl = ballsLimit(match);
    if (bl <= 0) return null;
    final st = InningsStats.compute(inn, match.settings);
    final rem = bl - st.legalBalls;
    return rem < 0 ? 0 : rem;
  }

  static double? requiredRunRate(Match match) {
    final need = runsNeeded(match);
    final balls = ballsRemaining(match);
    if (need == null || balls == null || balls <= 0) return null;
    return need * 6 / balls;
  }

  static String buildResult(Match match, Map<String, String> teamNames) {
    if (match.innings.length < 2) {
      if (match.status == 'abandoned') return 'Match abandoned';
      return 'Match in progress';
    }
    final first = InningsStats.compute(match.innings[0], match.settings);
    final second = InningsStats.compute(match.innings[1], match.settings);
    final firstName = teamNames[first.battingTeamId] ?? 'Team A';
    final secondName = teamNames[second.battingTeamId] ?? 'Team B';

    if (second.runs > first.runs) {
      final size = squadSize(match, second.battingTeamId);
      final limit = wicketLimit(match, size);
      final wktsLeft = limit - second.wickets;
      if (wktsLeft > 0) {
        return '$secondName won by $wktsLeft wicket${wktsLeft == 1 ? '' : 's'}';
      }
      return '$secondName won';
    } else if (first.runs > second.runs) {
      final margin = first.runs - second.runs;
      return '$firstName won by $margin run${margin == 1 ? '' : 's'}';
    }
    return 'Match tied';
  }
}
