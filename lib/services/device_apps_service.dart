import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/app_info.dart';

class DeviceAppsService {
  static const MethodChannel _channel = MethodChannel('com.appextractor/app_list');

  static Future<List<AppInfo>> getInstalledApps({bool includeSystemApps = true}) async {
    try {
      final result = await _channel.invokeMethod('getInstalledApps', {
        'includeSystemApps': includeSystemApps,
      });
      
      if (result != null) {
        final List<dynamic> appsJson = jsonDecode(result as String);
        return appsJson.map((json) {
          return AppInfo(
            appName: json['appName'] ?? json['packageName'],
            packageName: json['packageName'],
            apkPath: json['apkPath'],
            versionCode: json['versionCode'],
            versionName: json['versionName'],
            isSystemApp: json['isSystemApp'] ?? false,
          );
        }).toList();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to get installed apps: $e');
    }
  }
}
