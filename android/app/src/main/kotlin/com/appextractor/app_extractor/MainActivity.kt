package com.appextractor.app_extractor

import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.appextractor/app_list"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledApps" -> {
                    val includeSystem = call.argument<Boolean>("includeSystemApps") ?: true
                    val apps = getInstalledApps(includeSystem)
                    result.success(apps)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getInstalledApps(includeSystem: Boolean): String {
        val pm = packageManager
        val apps = JSONArray()
        val packages = pm.getInstalledApplications(PackageManager.GET_META_DATA)
        
        for (appInfo in packages) {
            val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            
            if (!includeSystem && isSystem) continue
            
            val appJson = JSONObject()
            appJson.put("appName", appInfo.loadLabel(pm).toString())
            appJson.put("packageName", appInfo.packageName)
            appJson.put("apkPath", appInfo.sourceDir)
            appJson.put("isSystemApp", isSystem)
            appJson.put("versionCode", try { 
                val pInfo = pm.getPackageInfo(appInfo.packageName, 0)
                pInfo.longVersionCode 
            } catch (e: Exception) { 0 })
            appJson.put("versionName", try {
                pm.getPackageInfo(appInfo.packageName, 0).versionName ?: "unknown"
            } catch (e: Exception) { "unknown" })
            
            apps.put(appJson)
        }
        
        return apps.toString()
    }
}
