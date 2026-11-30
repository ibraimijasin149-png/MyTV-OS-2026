package com.mytvos.mytv_os

import android.content.Intent
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mytvos/apps")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getApps" -> {
                        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                        val apps = packageManager.queryIntentActivities(intent, PackageManager.MATCH_ALL)
                            .map { info -> mapOf("name" to info.loadLabel(packageManager).toString(), "packageName" to info.activityInfo.packageName) }
                            .distinctBy { it["packageName"] }
                            .sortedBy { (it["name"] as String).lowercase() }
                        result.success(apps)
                    }
                    "launchApp" -> {
                        val pkg = call.argument<String>("packageName")
                        val launch = pkg?.let { packageManager.getLaunchIntentForPackage(it) }
                        if (launch == null) result.error("NOT_FOUND", "Applicazione non avviabile", null)
                        else { launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(launch); result.success(true) }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
