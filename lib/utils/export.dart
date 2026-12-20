import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../engine.dart';
import '../models.dart';
import '../store.dart';

String _safe(String s) {
  // The default PDF font set has no Devanagari glyphs; keep Latin-safe text.
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    buffer.writeCharCode(rune >= 32 && rune <= 126 ? rune : 63);
  }
  return buffer.toString();
}

class ExportService {
  static String shareText(Match match, AppState state) {
    final b = StringBuffer();
    b.writeln('🏏 ${_safe(match.displayName)}');
    if (match.settings.format.isNotEmpty) {
      b.writeln('Format: ${match.settings.format}'
          '${match.settings.oversPerInnings > 0 ? ' • ${match.settings.oversPerInnings} overs' : ''}');
    }
    b.writeln('');
    for (var i = 0; i < match.innings.length; i++) {
      final inn = match.innings[i];
      final st = InningsStats.compute(inn, match.settings);
      final name = state.teamNameMap[inn.battingTeamId] ?? 'Team';
      b.writeln('$name: ${st.runs}/${st.wickets} (${st.oversText} ov)');
    }
    if (match.resultText.isNotEmpty) {
      b.writeln('');
      b.writeln(_safe(match.resultText));
    }
    b.writeln('');
    b.writeln('— Cricket Scorebook Pro');
    return b.toString();
  }

  static String csvFor(Match match, AppState state) {
    final b = StringBuffer();
    b.writeln('Innings,Player,Runs,Balls,Fours,Sixes,StrikeRate,HowOut,Bowler,Fielder');
    for (final inn in match.innings) {
      final st = InningsStats.compute(inn, match.settings);
      final teamName = state.teamNameMap[inn.battingTeamId] ?? 'Team';
      for (final id in inn.battingOrder) {
        final bat = st.batters[id];
        if (bat == null || !bat.batted) continue;
        b.writeln(<String>[
          _csv(teamName),
          _csv(state.playerName(id)),
          '${bat.runs}',
          '${bat.balls}',
          '${bat.fours}',
          '${bat.sixes}',
          bat.strikeRate.toStringAsFixed(1),
          _csv(bat.isOut ? bat.howOut : (bat.retiredHurt ? 'Retired Hurt' : 'not out')),
          _csv(bat.bowlerId.isEmpty ? '' : state.playerName(bat.bowlerId)),
          _csv(bat.fielderId.isEmpty ? '' : state.playerName(bat.fielderId)),
        ].join(','));
      }
    }
    b.writeln('');
    b.writeln('Innings,Bowler,Overs,Balls,Runs,Wickets,Economy,Wides,NoBalls,Maidens');
    for (final inn in match.innings) {
      final st = InningsStats.compute(inn, match.settings);
      final teamName = state.teamNameMap[inn.bowlingTeamId] ?? 'Team';
      for (final id in inn.bowlingOrder) {
        final bw = st.bowlers[id];
        if (bw == null || !bw.bowled) continue;
        b.writeln(<String>[
          _csv(teamName),
          _csv(state.playerName(id)),
          bw.oversText(match.settings.ballsPerOver),
          '${bw.balls}',
          '${bw.runs}',
          '${bw.wickets}',
          bw.economy.toStringAsFixed(2),
          '${bw.wides}',
          '${bw.noBalls}',
          '${bw.maidens}',
        ].join(','));
      }
    }
    return b.toString();
  }

  static String _csv(String v) {
    if (v.contains(',') || v.contains('"')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  static Future<File> buildScorecardPdf(Match match, AppState state) async {
    final doc = pw.Document();
    final teamA = state.teamNameMap[match.teamAId] ?? match.teamAName;
    final teamB = state.teamNameMap[match.teamBId] ?? match.teamBName;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(bottom: 10),
          child: pw.Text(
            'Cricket Scorebook Pro',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (ctx) {
          final widgets = <pw.Widget>[
            pw.Text(
              _safe(match.displayName),
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _safe(<String>[
                if (match.settings.format.isNotEmpty) match.settings.format,
                if (match.settings.oversPerInnings > 0)
                  '${match.settings.oversPerInnings} overs',
                if (match.settings.ground.isNotEmpty) match.settings.ground,
                if (match.settings.ballType.isNotEmpty)
                  '${match.settings.ballType} ball',
              ].join('  |  ')),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 14),
          ];

          for (var i = 0; i < match.innings.length; i++) {
            final inn = match.innings[i];
            final st = InningsStats.compute(inn, match.settings);
            final batting = state.teamNameMap[inn.battingTeamId] ?? 'Team';
            widgets.add(
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 8, bottom: 6),
                child: pw.Text(
                  _safe('$batting  ${st.runs}/${st.wickets} (${st.oversText} ov)'),
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );

            final rows = <List<String>>[
              <String>['Batter', 'How out', 'R', 'B', '4s', '6s', 'SR'],
            ];
            for (final id in inn.battingOrder) {
              final bat = st.batters[id];
              if (bat == null || !bat.batted) continue;
              final how = bat.isOut
                  ? bat.howOut
                  : (bat.retiredHurt ? 'Retired Hurt' : 'not out');
              rows.add(<String>[
                _safe(state.playerName(id)),
                _safe(how),
                '${bat.runs}',
                '${bat.balls}',
                '${bat.fours}',
                '${bat.sixes}',
                bat.strikeRate.toStringAsFixed(1),
              ]);
            }
            widgets.add(
              pw.TableHelper.fromTextArray(
                headers: rows.first,
                data: rows.sublist(1),
                headerStyle: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColors.grey300),
                cellAlignment: pw.Alignment.centerLeft,
                cellAlignments: <int, pw.Alignment>{
                  2: pw.Alignment.center,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                },
              ),
            );

            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
                child: pw.Text(
                  _safe(
                    'Extras ${st.extrasTotal} '
                    '(wd ${st.wides}, nb ${st.noBalls}, b ${st.byes}, lb ${st.legByes}, p ${st.penalties})   '
                    'Total ${st.runs}/${st.wickets}  RR ${st.runRate.toStringAsFixed(2)}',
                  ),
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            );

            if (st.fow.isNotEmpty) {
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 2, bottom: 6),
                  child: pw.Text(
                    _safe(
                      'FoW: ${st.fow.map((f) => '${f.score}-${f.wicket} (${state.playerShort(f.batterId)}, ${f.oversText})').join(', ')}',
                    ),
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                  ),
                ),
              );
            }

            final bowlRows = <List<String>>[
              <String>['Bowler', 'O', 'R', 'W', 'Econ', 'Wd', 'Nb'],
            ];
            for (final id in inn.bowlingOrder) {
              final bw = st.bowlers[id];
              if (bw == null || !bw.bowled) continue;
              bowlRows.add(<String>[
                _safe(state.playerName(id)),
                bw.oversText(match.settings.ballsPerOver),
                '${bw.runs}',
                '${bw.wickets}',
                bw.economy.toStringAsFixed(2),
                '${bw.wides}',
                '${bw.noBalls}',
              ]);
            }
            widgets.add(
              pw.TableHelper.fromTextArray(
                headers: bowlRows.first,
                data: bowlRows.sublist(1),
                headerStyle: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColors.grey300),
                cellAlignments: <int, pw.Alignment>{
                  1: pw.Alignment.center,
                  2: pw.Alignment.center,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                },
              ),
            );
            widgets.add(pw.SizedBox(height: 14));
          }

          if (match.resultText.isNotEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.green100,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Text(
                  _safe(match.resultText),
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            );
          }

          if (match.notes.trim().isNotEmpty) {
            widgets.add(pw.SizedBox(height: 8));
            widgets.add(
              pw.Text(
                _safe('Notes: ${match.notes}'),
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            );
          }

          widgets.add(pw.SizedBox(height: 10));
          widgets.add(
            pw.Text(
              _safe('$teamA vs $teamB'),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          );

          return widgets;
        },
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      '${dir.path}/scorecard_${match.id}.pdf',
    );
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> sharePdf(File file, String text) async {
    try {
      await Share.shareXFiles(
        <XFile>[XFile(file.path)],
        text: text,
      );
    } catch (_) {
      await Share.share(text);
    }
  }

  static Future<void> copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}
