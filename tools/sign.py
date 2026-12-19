#!/usr/bin/env python3
"""Add a release signingConfig to the generated Android project."""
import os

ROOT = 'flutterapp/android'
APP = os.path.join(ROOT, 'app')

KTS_PRE = '''import java.util.Properties
import java.io.FileInputStream
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
'''

GRV_PRE = """def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}
"""

KTS_SIGN = '''android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }
'''

GRV_SIGN = """android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
"""


def patch(path, kts):
    if not os.path.exists(path):
        return False
    s = open(path).read()
    if 'keystoreProperties' in s:
        return True
    s = (KTS_PRE if kts else GRV_PRE) + s
    s = s.replace('android {', KTS_SIGN if kts else GRV_SIGN, 1)
    if kts:
        s = s.replace(
            'buildTypes {',
            'buildTypes {\n        getByName("release") {\n'
            '            signingConfig = signingConfigs.getByName("release")\n        }',
            1)
    else:
        s = s.replace(
            'buildTypes {',
            'buildTypes {\n        release {\n'
            '            signingConfig signingConfigs.release\n        }',
            1)
    # The Flutter template ships release { signingConfig = debug } and that
    # block sits AFTER anything we insert, so it always wins. Rewrite it.
    s = s.replace(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = signingConfigs.getByName("release")')
    s = s.replace(
        'signingConfig signingConfigs.debug',
        'signingConfig signingConfigs.release')

    open(path, 'w').write(s)
    return True


def main():
    done = []
    for name in ('build.gradle.kts', 'build.gradle'):
        p = os.path.join(APP, name)
        if os.path.exists(p):
            if patch(p, name.endswith('.kts')):
                done.append(name)
            break
    print('signing patched:', done or 'none')


if __name__ == '__main__':
    main()
