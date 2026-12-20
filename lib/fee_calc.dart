/// One place that works out what a student has paid and what they still owe.
/// Both apps use this, so the number can never differ between them.
class FeeCalc {
  /// A payment counts as received if its status says so in any wording the
  /// app has ever written: paid, PAID, Verified, VERIFIED, confirmed, success.
  /// The old check compared against the exact lowercase word 'paid', so a
  /// payment saved as 'VERIFIED' was silently ignored and the student looked
  /// as if they had never paid.
  static const _okStatus = {'paid', 'verified', 'confirmed', 'success', 'ok', 'received'};

  static double _sum(Map s, bool wantPaid) =>
      ((s['payments'] as List?) ?? []).whereType<Map>().fold(0.0, (a, p) {
        final st = '${p['status'] ?? ''}'.trim().toLowerCase();
        final isPaid = _okStatus.contains(st);
        if (isPaid != wantPaid) return a;
        return a + ((p['amt'] as num?)?.toDouble() ?? 0);
      });

  /// Statuses that mean "waiting for the office to confirm". A rejected or
  /// cancelled payment is deliberately NOT here - it is not money owed.
  static const _pendingStatus = {'pending', 'submitted', 'awaiting', 'unverified'};

  static double paid(Map s) => _sum(s, true);

  static double pending(Map s) =>
      ((s['payments'] as List?) ?? []).whereType<Map>().fold(0.0, (a, p) {
        final st = '${p['status'] ?? ''}'.trim().toLowerCase();
        if (!_pendingStatus.contains(st)) return a;
        return a + ((p['amt'] as num?)?.toDouble() ?? 0);
      });

  /// The month billing starts. Everything before it is free - the institute
  /// asked for a clean start in January rather than carrying old dues.
  static final DateTime sessionStart = DateTime(2027, 1);

  /// Months billed so far, counted from the session start, not from the day
  /// the child joined. A student admitted in February still owes January.
  static int months(Map s) {
    final n = DateTime.now();
    if (n.isBefore(sessionStart)) return 0;
    final m = (n.year - sessionStart.year) * 12 + (n.month - sessionStart.month) + 1;
    return m < 0 ? 0 : m;
  }

  static double billed(Map s) {
    final mfee = (s['mfee'] as num?)?.toDouble() ?? 0;
    if (mfee <= 0) return 0;
    final disc = (s['discount'] as num?)?.toDouble() ?? 0;
    final total = mfee * months(s) - disc;
    return total > 0 ? total : 0;
  }

  static double due(Map s) {
    final d = billed(s) - paid(s);
    return d > 0 ? d : 0;
  }

  static double lateFine(Map s) {
    if (due(s) <= 0) return 0;
    return (s['lateFine'] as num?)?.toDouble() ?? 0;
  }

  static double payable(Map s) => due(s) + lateFine(s);
  static bool hasFee(Map s) => ((s['mfee'] as num?)?.toDouble() ?? 0) > 0;
}
