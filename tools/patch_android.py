#!/usr/bin/env python3
"""Re-apply the Android fixes that `flutter create` wipes on every build.

flutter create rewrites MainActivity.kt, the res/mipmap folders and
build.gradle.kts each time, so anything we set there is gone by the time the
build starts. This runs AFTER create and restores all of it:

  1. MainActivity must extend FlutterFragmentActivity - local_auth requires it,
     and with plain FlutterActivity Android kills the app on launch.
  2. Launcher icons must be the institute logo, not Flutter's blue mark.
"""
import os, re, shutil

KOTLIN = """package com.srinarayana.institute

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.srinarayana.institute/merchant_upi"
    private val requestCode = 9091
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledUpiApps" -> {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
                        val pm = packageManager
                        val list = pm.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
                        val apps = mutableListOf<Map<String, String>>()
                        val seen = mutableSetOf<String>()
                        for (info in list) {
                            val pkg = info.activityInfo.packageName
                            if (seen.add(pkg)) {
                                apps.add(mapOf(
                                    "packageName" to pkg,
                                    "appName" to info.loadLabel(pm).toString()
                                ))
                            }
                        }
                        result.success(apps)
                    }
                    "startMerchantUpiPayment" -> {
                        if (pending != null) {
                            result.error("ALREADY_ACTIVE", "A payment is already open", null)
                            return@setMethodCallHandler
                        }
                        val pkg = call.argument<String>("packageName")
                        val vpa = call.argument<String>("merchantVpa") ?: ""
                        val name = call.argument<String>("merchantName") ?: ""
                        val code = call.argument<String>("merchantCode") ?: "8299"
                        val tr = call.argument<String>("txnRefId") ?: ""
                        val note = call.argument<String>("note") ?: "Institute Fee"
                        val amount = call.argument<String>("amount") ?: "1.00"
                        if (vpa.isEmpty()) {
                            result.error("NO_VPA", "The institute has not set its UPI id yet", null)
                            return@setMethodCallHandler
                        }
                        val uri = Uri.Builder()
                            .scheme("upi")
                            .authority("pay")
                            .appendQueryParameter("pa", vpa)
                            .appendQueryParameter("pn", name)
                            .appendQueryParameter("mc", code)
                            .appendQueryParameter("tr", tr)
                            .appendQueryParameter("tn", note)
                            .appendQueryParameter("am", amount)
                            .appendQueryParameter("cu", "INR")
                            .appendQueryParameter("mode", "02")
                            .build()
                        val intent = Intent(Intent.ACTION_VIEW, uri)
                        if (!pkg.isNullOrEmpty()) intent.setPackage(pkg)
                        try {
                            pending = result
                            startActivityForResult(intent, requestCode)
                        } catch (e: Exception) {
                            pending = null
                            result.error("APP_NOT_FOUND", "Could not open that UPI app", e.message)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == this.requestCode && pending != null) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                pending?.success(data.getStringExtra("response") ?: "Status=UNKNOWN")
            } else {
                pending?.success("Status=CANCELLED")
            }
            pending = null
        }
    }
}
"""

SIZES = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}


def main():
    root = 'flutterapp/android/app/src/main'
    kt_dir = os.path.join(root, 'kotlin/com/srinarayana/institute')
    os.makedirs(kt_dir, exist_ok=True)
    kt = os.path.join(kt_dir, 'MainActivity.kt')
    open(kt, 'w').write(KOTLIN)
    print('MainActivity -> FlutterFragmentActivity')

    # Any MainActivity left in another package folder would win, so remove them.
    for dirpath, _, files in os.walk(os.path.join(root, 'kotlin')):
        for f in files:
            p = os.path.join(dirpath, f)
            if f == 'MainActivity.kt' and os.path.abspath(p) != os.path.abspath(kt):
                os.remove(p)
                print('removed stray', p)

    # Copy the icon files that live in the repo. No imaging library is needed
    # here, because Pillow is not installed on the runner and the previous
    # version silently skipped the icons for exactly that reason.
    icon_src = 'flutterapp/tools/icons'
    if not os.path.isdir(icon_src):
        print('icon sources missing - icons skipped')
        return
    for d in SIZES:
        src = os.path.join(icon_src, f'ic_{d}.png')
        if not os.path.exists(src):
            print('missing', src)
            continue
        folder = os.path.join(root, 'res', f'mipmap-{d}')
        os.makedirs(folder, exist_ok=True)
        shutil.copyfile(src, os.path.join(folder, 'ic_launcher.png'))
        print('icon', d, os.path.getsize(os.path.join(folder, 'ic_launcher.png')), 'bytes')


if __name__ == '__main__':
    main()
