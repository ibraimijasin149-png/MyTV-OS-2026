package com.mytvos.mytv_os

import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.util.Base64
import java.io.ByteArrayOutputStream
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
                            .map { info ->
                                val drawable = info.loadIcon(packageManager)
                                val bitmap = Bitmap.createBitmap(96, 96, Bitmap.Config.ARGB_8888)
                                val canvas = Canvas(bitmap)
                                drawable.setBounds(0, 0, 96, 96)
                                drawable.draw(canvas)
                                val stream = ByteArrayOutputStream()
                                bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                                mapOf(
                                    "name" to info.loadLabel(packageManager).toString(),
                                    "packageName" to info.activityInfo.packageName,
                                    "icon" to Base64.encodeToString(stream.toByteArray(), Base64.NO_WRAP)
                                )
                            }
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
