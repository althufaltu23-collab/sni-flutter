#!/usr/bin/env python3
"""Give the background service a foreground type, or Android 14+ kills the app.

flutter create writes a fresh AndroidManifest.xml on every build, so the type
and its matching permissions have to be put back each time. Without them the
service start throws a SecurityException and Android shows the "this app has a
bug" box the moment the app opens.
"""
import os
import re
import sys

PERMS = [
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_LOCATION',
    'android.permission.FOREGROUND_SERVICE_DATA_SYNC',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.ACCESS_BACKGROUND_LOCATION',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.RECEIVE_BOOT_COMPLETED',
    'android.permission.WAKE_LOCK',
    'android.permission.USE_BIOMETRIC',
    'android.permission.USE_FINGERPRINT',
    'android.permission.INTERNET',
    'android.permission.CAMERA',
    'android.permission.RECORD_AUDIO',
    'android.permission.READ_MEDIA_IMAGES',
    'android.permission.READ_MEDIA_VIDEO',
]

SERVICE = 'id.flutter.flutter_background_service.BackgroundService'
TYPES = 'location|dataSync'


def main():
    p = sys.argv[1] if len(sys.argv) > 1 else \
        'flutterapp/android/app/src/main/AndroidManifest.xml'
    if not os.path.exists(p):
        print('manifest missing:', p)
        return
    s = open(p).read()

    if 'xmlns:tools' not in s:
        s = s.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)

    add = ''
    for x in PERMS:
        if x not in s:
            add += '    <uses-permission android:name="%s"/>\n' % x
    if add:
        s = s.replace('<application', add + '    <application', 1)

    if SERVICE in s:
        m = re.search(r'<service[^>]*' + re.escape(SERVICE) + r'[^>]*/?>', s)
        if m:
            block = m.group(0)
            if 'foregroundServiceType' not in block:
                new = block.replace(
                    '<service',
                    '<service\n            android:foregroundServiceType="%s"\n'
                    '            tools:replace="android:foregroundServiceType"' % TYPES,
                    1)
                s = s.replace(block, new, 1)
                print('service type set on', SERVICE)
            else:
                s = s.replace('foregroundServiceType="location"',
                              'foregroundServiceType="%s"' % TYPES, 1)
                print('service type already present, widened')
    else:
        entry = ('    <service\n'
                 '        android:name="%s"\n'
                 '        android:foregroundServiceType="%s"\n'
                 '        android:exported="true"\n'
                 '        tools:replace="android:foregroundServiceType" />\n'
                 % (SERVICE, TYPES))
        s = s.replace('</application>', entry + '    </application>', 1)
        print('service entry added')

    open(p, 'w').write(s)
    print('manifest patched')


if __name__ == '__main__':
    main()
