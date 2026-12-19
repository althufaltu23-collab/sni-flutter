import 'package:flutter/services.dart';

/// Talks to the Android side to pay through the UPI apps actually installed on
/// this phone, and reads the bank's real reply when the app comes back.
///
/// On iOS there is no such channel, so the caller falls back to the plain link.
class UpiNative {
  static const _ch = MethodChannel('com.srinarayana.institute/merchant_upi');

  static Future<List<Map<String, String>>> installed() async {
    try {
      final r = await _ch.invokeMethod('getInstalledUpiApps');
      return (r as List).map((e) => Map<String, String>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Opens the chosen app with the exact amount and returns the raw reply,
  /// e.g. "txnId=...&responseCode=00&Status=SUCCESS&txnRef=...".
  static Future<String> pay({
    required String packageName,
    required String vpa,
    required String name,
    required String txnRef,
    required String note,
    required double amount,
  }) async {
    try {
      final r = await _ch.invokeMethod('startMerchantUpiPayment', {
        'packageName': packageName,
        'merchantVpa': vpa,
        'merchantName': name,
        'merchantCode': '8299',
        'txnRefId': txnRef,
        'note': note,
        'amount': amount.toStringAsFixed(2),
      });
      return '${r ?? ''}';
    } on PlatformException catch (e) {
      return 'Status=ERROR&message=${e.message ?? e.code}';
    } catch (_) {
      return 'Status=ERROR';
    }
  }

  /// "txnId=abc&Status=SUCCESS" becomes a map.
  static Map<String, String> parse(String raw) {
    final out = <String, String>{};
    for (final part in raw.split('&')) {
      final i = part.indexOf('=');
      if (i > 0) out[part.substring(0, i)] = part.substring(i + 1);
    }
    return out;
  }

  static String status(Map<String, String> m) =>
      (m['Status'] ?? m['status'] ?? '').toUpperCase();

  static bool ok(Map<String, String> m) {
    final s = status(m);
    return s == 'SUCCESS' || s == 'SUBMITTED';
  }
}
