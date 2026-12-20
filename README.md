# Cricket Scorebook Pro

Complete offline-first cricket scoring app built with Flutter.

## Features
- Flexible team size: 2 vs 2 ... 11 vs 11 plus custom
- Every field optional - a match can start with just two team names
- Ball by ball scoring: 0-6 runs, wide, no ball, bye, leg bye, penalty, dead ball
- All wicket types with bowler/fielder credit
- Undo, edit settings, change bowler/batter mid-innings
- Auto scorecard, fall of wickets, partnerships, commentary
- Career stats for every player (batting, bowling, fielding, MVP)
- Teams, tournaments, points table with NRR
- Worm chart, Manhattan chart, wagon wheel
- PDF scorecard + CSV export + share
- Dark and light theme, fully offline (local storage)

## Build
The APK is built automatically by GitHub Actions on every push to `main`.
See `.github/workflows/build-apk.yml` - download the artifact from the Actions run.

To build locally:
```
flutter pub get
flutter build apk --release
```
