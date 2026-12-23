import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';
import 'ui.dart';

/// Where the child is right now.
///
/// The newest position is kept on the student's own record, so a parent who
/// signs in on a different phone sees it without needing the child's phone.
class LocViewScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  const LocViewScreen({super.key, required this.student});

  /// Every point of the last 24 hours, newest first. Points older than a day
  /// are dropped by the service, so this list always starts fresh each day.
  List<Widget> _routeRows() {
    final route = ((student['route'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        .reversed
        .toList();
    if (route.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Text('No points yet today.',
              style: TextStyle(fontSize: 12, color: T.dim)),
        )
      ];
    }
    return route.map((r) {
      final at = '${r['at'] ?? ''}'.replaceFirst('T', ' ').split('.').first;
      // The sender writes latitude/longitude; older points used lat/lng.
      // Read both so old and new routes both draw.
      final la = ((r['lat'] ?? r['latitude']) as num?)?.toDouble() ?? 0;
      final ln = ((r['lng'] ?? r['longitude']) as num?)?.toDouble() ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          const Icon(Icons.circle, size: 8, color: T.green),
          const SizedBox(width: 10),
          Expanded(
            child: Text(at,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: T.ink)),
          ),
          Text('${la.toStringAsFixed(4)}, ${ln.toStringAsFixed(4)}',
              style: const TextStyle(fontSize: 11, color: T.dim)),
        ]),
      );
    }).toList();
  }


  /// Opens the day's walk on Google Maps as a full path, so the office sees
  /// the route the child actually took, not just one pin.
  Future<void> _openFullRoute() async {
    final pts = _points();
    if (pts.isEmpty) {
      await launchUrl(
          Uri.parse('https://www.google.com/maps/search/?api=1&query='
              '${student['lastLat']},${student['lastLng']}'),
          mode: LaunchMode.externalApplication);
      return;
    }
    // Google Maps takes origin, destination and up to 8 waypoints.
    final origin = pts.first;
    final dest = pts.last;
    final mid = pts.length > 2
        ? pts.sublist(1, pts.length - 1).take(8).join('|')
        : '';
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1'
        '&origin=$origin&destination=$dest'
        '${mid.isEmpty ? '' : '&waypoints=$mid'}'
        '&travelmode=driving');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Every stored point of today's route as "lat,lng", oldest first.
  List<String> _points() {
    final raw = (student['route'] as List?) ?? [];
    final out = <String>[];
    for (final r in raw) {
      if (r is! Map) continue;
      final la = ((r['lat'] ?? r['latitude']) as num?)?.toDouble();
      final ln = ((r['lng'] ?? r['longitude']) as num?)?.toDouble();
      if (la == null || ln == null) continue;
      if (la == 0 && ln == 0) continue;
      out.add('$la,$ln');
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final lat = (student['lastLat'] as num?)?.toDouble();
    final lng = (student['lastLng'] as num?)?.toDouble();
    final at = '${student['lastAt'] ?? ''}';
    final has = lat != null && lng != null;

    return Scaffold(
      appBar: U.header(context, 'Location'),
      backgroundColor: T.canvas,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 96), children: [
        if (!has)
          U.empty(Icons.location_off_rounded, 'No Location Yet',
              'The position appears here once the student\'s phone has shared it.')
        else ...[
          U.card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.place_rounded, color: T.red, size: 20),
                const SizedBox(width: 8),
                const Text('Last known position',
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800, color: T.ink)),
              ]),
              const SizedBox(height: 10),
              Text('${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: T.navy)),
              if (at.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('at ${at.replaceFirst('T', ' ').split('.').first}',
                    style: const TextStyle(fontSize: 11.5, color: T.dim)),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => launchUrl(
                  Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.map_rounded, size: 18),
              label: const Text('Open in Maps'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: T.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => launchUrl(
                  Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.directions_rounded, size: 18),
              label: const Text('Directions'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openFullRoute,
              icon: const Icon(Icons.route_rounded, size: 18),
              label: const Text('See the whole route on the map'),
            ),
          ),
          const SizedBox(height: 16),
          U.section("Today's route"),
          Container(
            decoration: T.card,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(children: _routeRows()),
          ),
        ],
      ]),
    );
  }
}
