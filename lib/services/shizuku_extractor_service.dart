import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import '../models/app_info.dart';
import '../models/extraction_result.dart';
import 'shizuku_service.dart';
import 'apk_analyzer.dart';

class ShizukuExtractorService {
  final ShizukuService _shizuku = ShizukuService();
  final ApkAnalyzer _analyzer = ApkAnalyzer();

  /// Extract app data using Shizuku (deeper access)
  Future<ExtractionResult> extractAppShizuku(AppInfo app) async {
    final tempDir = await getTemporaryDirectory();
    final extractionDir = Directory('${tempDir.path}/${app.packageName}_shizuku');
    if (await extractionDir.exists()) {
      await extractionDir.delete(recursive: true);
    }
    await extractionDir.create(recursive: true);

    List<String> extractedFiles = [];
    List<String> uiLayouts = [];
    List<String> assets = [];
    List<String> resources = [];
    List<String> manifestInfo = [];
    List<String> dexInfo = [];

    // Create directories
    final shizukuDir = '$extractionDir/shizuku_data';
    final apkDir = '$extractionDir/apk_extracted';
    await Directory(shizukuDir).create(recursive: true);
    await Directory(apkDir).create(recursive: true);

    // Step 1: Get full dumpsys info
    final fullInfo = await _shizuku.getFullAppInfo(app.packageName);
    final dumpsysFile = File('$shizukuDir/dumpsys_full.json');
    await dumpsysFile.writeAsString(jsonEncode(fullInfo));
    extractedFiles.add('shizuku_data/dumpsys_full.json');
    manifestInfo.addAll([
      'Dumpsys data collected via Shizuku',
      'Data directory: ${fullInfo['data_dir'] ?? "unknown"}',
      'Native lib dir: ${fullInfo['native_lib_dir'] ?? "unknown"}',
      'APK paths: ${(fullInfo['apk_paths'] as List?)?.join(", ") ?? "unknown"}',
    ]);

    // Step 2: Get activities info
    final activities = await _shizuku.getActivities(app.packageName);
    final activitiesFile = File('$shizukuDir/activities.txt');
    await activitiesFile.writeAsString(activities);
    extractedFiles.add('shizuku_data/activities.txt');
    manifestInfo.add('Activities: ${activities.length} entries found');

    // Step 3: Get services info
    final servicesResult = await _shizuku.runShellCommand(
      'dumpsys package ${app.packageName} | grep -E "ServiceRecord|ServiceInfo|android:name=.*service" | head -40',
    );
    final servicesFile = File('$shizukuDir/services.txt');
    await servicesFile.writeAsString(servicesResult);
    extractedFiles.add('shizuku_data/services.txt');

    // Step 4: Get receivers info
    final receiversResult = await _shizuku.runShellCommand(
      'dumpsys package ${app.packageName} | grep -E "ReceiverRecord|ReceiverInfo|android:name=.*receiver" | head -40',
    );
    final receiversFile = File('$shizukuDir/receivers.txt');
    await receiversFile.writeAsString(receiversResult);
    extractedFiles.add('shizuku_data/receivers.txt');

    // Step 5: Get providers info
    final providersResult = await _shizuku.queryContentProviders(app.packageName);
    final providersFile = File('$shizukuDir/providers.txt');
    await providersFile.writeAsString(providersResult);
    extractedFiles.add('shizuku_data/providers.txt');

    // Step 6: Get permissions
    final permissions = await _shizuku.getGrantedPermissions(app.packageName);
    final permFile = File('$shizukuDir/permissions.txt');
    await permFile.writeAsString(permissions.join('\n'));
    extractedFiles.add('shizuku_data/permissions.txt');

    // Step 7: Get app data directory contents
    final dataDirContents = await _shizuku.listAppData(app.packageName);
    final dataDirFile = File('$shizukuDir/data_dir_listing.txt');
    await dataDirFile.writeAsString(dataDirContents.join('\n'));
    extractedFiles.add('shizuku_data/data_dir_listing.txt');

    // Step 8: Copy app data (if possible via Shizuku)
    try {
      await _shizuku.copyAppDataDir(app.packageName, shizukuDir);
      extractedFiles.add('shizuku_data/shared_prefs.xml');
      extractedFiles.add('shizuku_data/databases/');
      extractedFiles.add('shizuku_data/files/');
    } catch (_) {
      // Data copy may fail, that's okay
    }

    // Step 9: Extract APK contents (same as normal method)
    if (app.apkPath != null && await File(app.apkPath!).exists()) {
      // Copy APK
      final apkCopy = File('$apkDir/base.apk');
      await File(app.apkPath!).copy(apkCopy.path);
      extractedFiles.add('apk_extracted/base.apk');

      // Extract APK
      final apkContents = await _analyzer.extractApkContents(
        app.apkPath!,
        apkDir,
      );
      extractedFiles.addAll(apkContents.extractedFiles.map((f) => 'apk_extracted/$f'));
      uiLayouts.addAll(apkContents.uiLayouts);
      assets.addAll(apkContents.assets);
      resources.addAll(apkContents.resources);
      dexInfo.addAll(apkContents.dexEntries);
    }

    // Step 10: Generate enhanced UI dump
    final uiDump = await _analyzer.generateUiDump(app, apkDir);
    extractedFiles.add('apk_extracted/ui_dump.json');
    uiLayouts.add('ui_dump.json');

    // Step 11: Generate Shizuku-enhanced report
    final report = await _generateShizukuReport(app, extractionDir.path, fullInfo);
    extractedFiles.add('shizuku_data/report.txt');

    // Step 12: Create component summary
    final components = await _generateComponentSummary(app.packageName);
    final componentsFile = File('$shizukuDir/component_summary.json');
    await componentsFile.writeAsString(jsonEncode(components));
    extractedFiles.add('shizuku_data/component_summary.json');

    // Calculate total size
    double totalSize = 0;
    await for (final entity in extractionDir.list(recursive: true)) {
      if (entity is File) {
        totalSize += await entity.length();
      }
    }

    // Create ZIP
    final zipPath = '${tempDir.path}/${app.packageName}_shizuku_extracted.zip';
    final zipFile = File(zipPath);
    if (await zipFile.exists()) {
      await zipFile.delete();
    }

    final archive = Archive();
    await _addDirectoryToArchive(archive, extractionDir.path, extractionDir.path);
    final zipData = ZipEncoder().encode(archive);
    await zipFile.writeAsBytes(zipData!);

    return ExtractionResult(
      appName: app.appName,
      packageName: app.packageName,
      extractionTime: DateTime.now(),
      extractedFiles: extractedFiles,
      uiLayouts: uiLayouts,
      assets: assets,
      resources: resources,
      manifestInfo: manifestInfo,
      dexInfo: dexInfo,
      totalSizeMB: totalSize / (1024 * 1024),
      zipFilePath: zipPath,
    );
  }

  Future<Map<String, dynamic>> _generateComponentSummary(String packageName) async {
    final summary = <String, dynamic>{};

    // Get all component info
    final result = await _shizuku.runShellCommand(
      'dumpsys package $packageName | grep -E "^[ ]+[0-9a-f]+ [a-zA-Z\\\\\$]" | head -100',
    );

    final activities = <String>[];
    final services = <String>[];
    final receivers = <String>[];
    final providers = <String>[];

    for (final line in result.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.contains('Activity')) {
        activities.add(trimmed);
      } else if (trimmed.contains('Service')) {
        services.add(trimmed);
      } else if (trimmed.contains('Receiver')) {
        receivers.add(trimmed);
      } else if (trimmed.contains('Provider')) {
        providers.add(trimmed);
      }
    }

    summary['package'] = packageName;
    summary['timestamp'] = DateTime.now().toIso8601String();
    summary['activities'] = activities;
    summary['services'] = services;
    summary['receivers'] = receivers;
    summary['providers'] = providers;
    summary['total_activities'] = activities.length;
    summary['total_services'] = services.length;
    summary['total_receivers'] = receivers.length;
    summary['total_providers'] = providers.length;

    return summary;
  }

  Future<String> _generateShizukuReport(
    AppInfo app,
    String extractionDir,
    Map<String, dynamic> dumpsysInfo,
  ) async {
    final reportFile = File('$extractionDir/shizuku_data/report.txt');
    final buffer = StringBuffer();
    buffer.writeln('=== SHIZUKU APP EXTRACTION REPORT ===');
    buffer.writeln('Method: Shizuku/ADB (Elevated Privileges)');
    buffer.writeln('App Name: ${app.appName}');
    buffer.writeln('Package: ${app.packageName}');
    buffer.writeln('Version: ${app.versionName ?? "Unknown"} (${app.versionCode ?? "?"})');
    buffer.writeln('Extracted: ${DateTime.now().toIso8601String()}');
    buffer.writeln('');
    buffer.writeln('=== SHIZUKU ACCESS ===');
    buffer.writeln('Data Directory: ${dumpsysInfo['data_dir'] ?? "unknown"}');
    buffer.writeln('Native Library: ${dumpsysInfo['native_lib_dir'] ?? "unknown"}');
    buffer.writeln('APK Paths: ${dumpsysInfo['apk_paths']}');
    buffer.writeln('Permissions: ${(dumpsysInfo['permissions'] as List?)?.length ?? 0} granted');
    buffer.writeln('');
    buffer.writeln('=== EXTRACTED DATA ===');
    buffer.writeln('1. Full dumpsys output (package info)');
    buffer.writeln('2. Activity registry');
    buffer.writeln('3. Service registry');
    buffer.writeln('4. Broadcast receivers');
    buffer.writeln('5. Content providers');
    buffer.writeln('6. Granted permissions list');
    buffer.writeln('7. Data directory listing');
    buffer.writeln('8. Shared preferences');
    buffer.writeln('9. Databases');
    buffer.writeln('10. Files directory');
    buffer.writeln('11. APK with full resources');
    buffer.writeln('12. UI layout analysis');
    buffer.writeln('13. Component summary');
    buffer.writeln('');
    buffer.writeln('=== ADVANTAGES OF SHIZUKU MODE ===');
    buffer.writeln('- Access to app data directory');
    buffer.writeln('- Can read shared preferences');
    buffer.writeln('- Can access app databases');
    buffer.writeln('- Full dumpsys package dump');
    buffer.writeln('- Component registry access');
    buffer.writeln('- Permission analysis');
    buffer.writeln('');
    await reportFile.writeAsString(buffer.toString());
    return reportFile.path;
  }

  Future<void> _addDirectoryToArchive(
    Archive archive,
    String dirPath,
    String rootPath,
  ) async {
    final dir = Directory(dirPath);
    await for (final entity in dir.list(recursive: false)) {
      if (entity is File) {
        final relativePath = entity.path.substring(rootPath.length + 1);
        final bytes = await entity.readAsBytes();
        final archiveFile = ArchiveFile(relativePath, bytes.length, bytes);
        archive.addFile(archiveFile);
      } else if (entity is Directory) {
        await _addDirectoryToArchive(archive, entity.path, rootPath);
      }
    }
  }
}
