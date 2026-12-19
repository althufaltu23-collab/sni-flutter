# SNI — repair log

Every entry below is a real defect found in the supplied project, with the exact
symptom it produced and what was changed. Nothing here was recreated from
scratch; the existing application, features, UI, assets, logo, Firebase project
and both panels are untouched.

---

## 1. `.gitignore` excluded the entire Android source

**Symptom:** `android/` was listed as a single ignored path, so none of
`settings.gradle.kts`, `build.gradle.kts`, `AndroidManifest.xml`, `MainActivity.kt`
or the resource folders would ever reach GitHub. A cloud build would check out a
project with no Android module and fail immediately.

**Fixed in** `.gitignore` — replaced the blanket rule with build output only:

```
android/.gradle/
android/app/build/
android/build/
android/local.properties
android/key.properties
android/app/*.keystore
android/app/*.jks
```

The source is now committed; the keystore and passwords stay out, as they must.

---

## 2. `android/gradle.properties` carried this machine's paths

**Symptom:** the file contained a trust store path and proxy settings that exist
only on the build machine that produced the earlier APKs:

```
-Djavax.net.ssl.trustStore=/scratch/work/trust.jks
-Dhttps.proxyHost=127.0.0.1  -Dhttps.proxyPort=3128
```

On any other machine those point at nothing. Gradle fails to open the trust store,
or routes every download through a proxy that is not there.

**Fixed in** `android/gradle.properties` — machine-specific entries removed. Only
memory sizing, the daemon switch, worker count and AndroidX flags remain.

---

## 3. Gradle wrapper pointed at a local file

**Symptom:** `distributionUrl=file\:/scratch/work/gradle.zip`. On GitHub there is no
such file, so the wrapper cannot start Gradle at all.

**Fixed in** `android/gradle/wrapper/gradle-wrapper.properties`:

```
distributionUrl=https\://services.gradle.org/distributions/gradle-8.10.2-bin.zip
```

---

## 4. Release builds were silently signed with the debug key

**Symptom:** `android/app/build.gradle.kts` declared the release build type twice:

```kotlin
buildTypes {
    getByName("release") { signingConfig = signingConfigs.getByName("release") }
    release { signingConfig = signingConfigs.getByName("debug") }   // wins
}
```

The second block overwrites the first, so every "release" APK was debug-signed.
It installs by sideload, but Play rejects it, and it is not a distribution
identity.

**Fixed in** `android/app/build.gradle.kts` — one release block only, which uses
the real keystore when `android/key.properties` exists and falls back to the debug
key otherwise, so a local test build still works while CI produces a proper
release build when secrets are supplied.

---

## 5. The Firebase Google Services plugin was never applied

**Symptom:** `google-services.json` was present and correct, but neither Gradle
file declared `com.google.gms.google-services`. Without the plugin the JSON is
never turned into Android resources, so `FirebaseApp.initializeApp` finds no
options and every Firebase call fails at runtime — auth, Firestore and messaging
alike.

**Fixed in**

- `android/settings.gradle.kts` → `id("com.google.gms.google-services") version "4.4.2" apply false`
- `android/app/build.gradle.kts` → `id("com.google.gms.google-services")`

Verified that `android/app/google-services.json` declares both packages:

```
project: sri-narayana-institute
  com.srinarayana.institute
  com.srinarayana.institute.admin
```

---

## 6. The workflow used `secrets` inside a step-level `if:`

**Symptom:** `if: ${{ secrets.KEYSTORE_BASE64 != '' }}`. The `secrets` context is
not dependable in a step condition; the step is skipped or the workflow fails to
parse, so the keystore is never written even when the secret exists.

**Fixed in** `.github/workflows/flutter.yml` — the secret is passed through `env`
and the decision is made in the shell:

```yaml
env:
  KEYSTORE_BASE64: ${{ secrets.KEYSTORE_BASE64 }}
run: |
  if [ -z "${KEYSTORE_BASE64:-}" ]; then
    echo "::warning::no keystore - this build will be DEBUG-signed"
    exit 0
  fi
```

---

## 7. The workflow referenced directories and scripts that do not exist

**Symptom:** twenty references to `flutterapp/…` and calls to
`tools/patch_gradle.py`, `tools/patch_android.py`, `tools/patch_manifest.py` and
`tools/sign.py`. The project root already *is* the Flutter app, so every path was
one level too deep, and the helper scripts were incomplete. The workflow could not
reach the build step.

**Fixed in** `.github/workflows/flutter.yml` — rewritten against the real layout:

- no `flutterapp/` prefix anywhere (verified: zero occurrences)
- no dependency on any helper script
- `subosito/flutter-action` pinned to Flutter 3.29.0, Java 17 via `setup-java`
- `flutter pub get`, `flutter analyze`, `flutter test` before building
- student APK + AAB, then admin APK + AAB with `--target lib/main_admin.dart`
- a verification step that prints package id, label, `classes.dex`,
  `lib/arm64-v8a/libapp.so` and `lib/arm64-v8a/libflutter.so` for each APK
- artifacts uploaded with `if: always()` so logs and partial output survive a failure
- the job fails when a required build step fails — no `continue-on-error` on the builds

---

## 8. Fifteen admin screens saved by rewriting the whole document from a stale copy

**Symptom:** four files rebuilt the entire Firestore `content` document from the
`widget.db` snapshot taken when the screen opened, then wrote it back:

```dart
final data = Map<String, dynamic>.from(widget.db);   // frozen snapshot
...
await Services.save('content', data);
```

If two people saved close together, the later write erased the earlier one. This
is the same defect that made saves appear to vanish.

**Fixed in** `admin_actions.dart` (3), `admin_actions2.dart` (2),
`admin_actions3.dart` (6), `admin_actions4.dart` (4) — 15 sites now read the
current server state before applying their own change:

```dart
final data = Map<String, dynamic>.from(await Api.loadAll());
```

`import 'api.dart';` was added to those four files.

---

## 9. Doubts screen had the same defect

Already corrected before this pass; recorded here for completeness.
`admin_actions5.dart` now uses `Store.update('content', …)` so only the `doubts`
key is written.

---

## 10. Login and ID-card logo

**Symptom:** the logo sat inside a white circle with a white border, so the edge
disappeared and the artwork looked cut off.

**Fixed in** `login.dart`, `main_admin.dart`, `profile.dart` — rounded square,
3 px gold border, tighter padding and `BoxFit.cover` with centre alignment, so the
logo fills its frame cleanly. The ID card now carries the same framed logo at its
head.

---

## Validation performed

| Check | Result |
|---|---|
| `flutter pub get` | resolved, 97 packages have newer incompatible versions (not changed — no verified need) |
| `flutter analyze` | **0 errors**, 79 info-level notes |
| `flutter test` | **15 of 15 pass** |
| YAML parse of the workflow | valid, 19 steps |
| `flutterapp/` references in the workflow | 0 |
| Machine paths (`/scratch/`) anywhere in committed config | 0 |
| Hardcoded secrets in `lib/` and `android/` | none beyond the public Firebase web key |
| Student entry point | `lib/main.dart` present |
| Admin entry point | `lib/main_admin.dart` present |
| Firebase config | present, both package ids declared |
| MainActivity | `FlutterFragmentActivity`, UPI method channel intact |

---

## Not done, and why

**The APK and AAB files were not produced.** This machine has 1.5 GB of RAM and a
1.5 GB address-space cap; the Dart AOT step needs about 4 GB. Two runs were left
for 50 minutes and 2 hours and both were killed by the timeout with no artifact.
Two additional obstacles exist only here: `plugins-artifacts.gradle.org` is
blocked, and Java does not inherit the proxy.

**The GitHub Actions run was not executed.** The connected token has no `repo`
scope, so the workflow could not be pushed or triggered from here.

**Nothing was tested at runtime.** No APK was installed and launched, so no claim
is made about screens, data flow or behaviour on a device.

---

## Signing, clearly separated

**Testing build** — no secrets supplied. The release build type falls back to the
debug key. The APK installs by sideload and is fine for checking behaviour. It is
**not** Play Store ready: Play rejects debug-signed uploads, and the signing
identity is not yours, so an app published with it could never be updated with a
proper key.

**Production build** — four repository secrets supply a real keystore:

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | `base64 -w0 upload-keystore.jks` |
| `STORE_PASSWORD` | keystore password |
| `KEY_PASSWORD` | key password |
| `KEY_ALIAS` | `upload` |

No password or key is stored in the source, and none is requested here.
