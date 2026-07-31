class AppInfo {
  final String appName;
  final String packageName;
  final String? apkPath;
  final int? versionCode;
  final String? versionName;
  final int? dataSize;
  final bool isSystemApp;

  AppInfo({
    required this.appName,
    required this.packageName,
    this.apkPath,
    this.versionCode,
    this.versionName,
    this.dataSize,
    this.isSystemApp = false,
  });

  String get formattedSize {
    if (dataSize == null) return 'Unknown';
    if (dataSize! < 1024) return '${dataSize}B';
    if (dataSize! < 1024 * 1024) return '${(dataSize! / 1024).toStringAsFixed(1)}KB';
    if (dataSize! < 1024 * 1024 * 1024) return '${(dataSize! / (1024 * 1024)).toStringAsFixed(1)}MB';
    return '${(dataSize! / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB';
  }

  factory AppInfo.fromDeviceApps(dynamic app) {
    return AppInfo(
      appName: app.appName ?? app.packageName,
      packageName: app.packageName,
      apkPath: app.apkFilePath,
      versionCode: app.versionCode,
      versionName: app.versionName,
      isSystemApp: app.systemApp ?? false,
    );
  }
}
