import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import '../models/app_info.dart';
import '../models/extraction_result.dart';
import 'apk_analyzer.dart';
import 'decompilation_service.dart';

class AppExtractorService {
  final ApkAnalyzer _analyzer = ApkAnalyzer();
  final DecompilationService _decompiler = DecompilationService();

  /// Extract all data from an app and create a ZIP file
  Future<ExtractionResult> extractApp(AppInfo app) async {
    // Create extraction directory
    final tempDir = await getTemporaryDirectory();
    final extractionDir = Directory('${tempDir.path}/${app.packageName}');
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

    // Step 1: Copy APK file
    if (app.apkPath != null && await File(app.apkPath!).exists()) {
      final apkCopy = File('${extractionDir.path}/base.apk');
      await File(app.apkPath!).copy(apkCopy.path);
      extractedFiles.add('base.apk');

      // Step 2: Extract APK contents
      final apkContents = await _analyzer.extractApkContents(
        app.apkPath!,
        extractionDir.path,
      );

      manifestInfo.addAll(apkContents.manifestEntries);
      dexInfo.addAll(apkContents.dexEntries);
      extractedFiles.addAll(apkContents.extractedFiles);
      uiLayouts.addAll(apkContents.uiLayouts);
      assets.addAll(apkContents.assets);
      resources.addAll(apkContents.resources);

      // Step 3: Generate UI dump from APK resources
      final uiDump = await _analyzer.generateUiDump(app, extractionDir.path);
      extractedFiles.add('ui_dump.json');
      uiLayouts.add('ui_dump.json');

      // Step 4: Extract resource values
      final resourceValues = await _analyzer.extractResourceValues(app, extractionDir.path);
      extractedFiles.add('resources.json');
      resources.add('resources.json');

      // Step 5: Run decompilation analysis (handles obfuscated code)
      final decompDir = '${extractionDir.path}/decompilation';
      await Directory(decompDir).create(recursive: true);
      final decompResults = await _decompiler.fullDecompile(
        app,
        app.apkPath!,
        decompDir,
      );

      // Save decompilation results
      final decompJson = File('$decompDir/results.json');
      await decompJson.writeAsString(jsonEncode(decompResults));
      extractedFiles.add('decompilation/results.json');

      final reportPath = decompResults['report_path'] as String?;
      if (reportPath != null) {
        extractedFiles.add('decompilation/decompilation_report.txt');
      }

      // Collect decompilation metadata
      final dexAnalysis = decompResults['dex_analysis'] as Map<String, dynamic>? ?? {};
      final obfuscationLevel = dexAnalysis['obfuscation_detected'] as String?;
      final detectedFrameworks = (dexAnalysis['detected_frameworks'] as List<String>? ?? [])
          .cast<String>();
      final detectedLibraries = (dexAnalysis['detected_libraries'] as List<String>? ?? [])
          .cast<String>();
      final detectedSDKs = (dexAnalysis['detected_sdks'] as List<String>? ?? [])
          .cast<String>();
      final totalClasses = dexAnalysis['total_classes'] as int? ?? 0;
      final totalMethods = dexAnalysis['total_methods'] as int? ?? 0;
      final totalStrings = dexAnalysis['total_strings'] as int? ?? 0;

      // Add obfuscation report
      final obfuscationFile = File('$decompDir/obfuscation_report.txt');
      final buffer = StringBuffer();
      buffer.writeln('=== OBFUSCATION ANALYSIS ===');
      buffer.writeln('Level: $obfuscationLevel');
      buffer.writeln('Type: ${dexAnalysis['obfuscation_type'] ?? "Unknown"}');
      buffer.writeln('');
      buffer.writeln('Total Classes: $totalClasses');
      buffer.writeln('Total Methods: $totalMethods');
      buffer.writeln('Total Strings: $totalStrings');
      buffer.writeln('');
      if (detectedFrameworks.isNotEmpty) {
        buffer.writeln('Detected Frameworks:');
        for (final fw in detectedFrameworks) {
          buffer.writeln('  - $fw');
        }
        buffer.writeln('');
      }
      if (detectedLibraries.isNotEmpty) {
        buffer.writeln('Detected Libraries:');
        for (final lib in detectedLibraries) {
          buffer.writeln('  - $lib');
        }
        buffer.writeln('');
      }
      if (detectedSDKs.isNotEmpty) {
        buffer.writeln('Detected SDKs:');
        for (final sdk in detectedSDKs) {
          buffer.writeln('  - $sdk');
        }
        buffer.writeln('');
      }
      buffer.writeln('=== NOTE ON OBFUSCATION ===');
      buffer.writeln('Even if code is obfuscated (ProGuard/R8), this app can still:');
      buffer.writeln('1. Extract all UI layouts and resources (obfuscation doesn\'t affect these)');
      buffer.writeln('2. Extract all assets, images, and media files');
      buffer.writeln('3. Parse AndroidManifest.xml for activities, services, permissions');
      buffer.writeln('4. Detect framework and library usage from class patterns');
      buffer.writeln('5. Extract string literals from DEX (many survive obfuscation)');
      buffer.writeln('6. Generate class/method enumeration');
      buffer.writeln('');
      buffer.writeln('For full source decompilation, use jadx on the extracted APK.');
      await obfuscationFile.writeAsString(buffer.toString());
      extractedFiles.add('decompilation/obfuscation_report.txt');

      // Step 6: Generate app structure report
      final report = await _generateReport(app, extractionDir.path);
      extractedFiles.add('report.txt');

      // Calculate total size
      double totalSize = 0;
      await for (final entity in extractionDir.list(recursive: true)) {
        if (entity is File) {
          totalSize += await entity.length();
        }
      }

      // Step 7: Create ZIP file
      final zipPath = '${tempDir.path}/${app.packageName}_extracted.zip';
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
        decompilationData: decompResults,
        obfuscationLevel: obfuscationLevel,
        detectedFrameworks: detectedFrameworks,
        detectedLibraries: detectedLibraries,
        detectedSDKs: detectedSDKs,
        totalClasses: totalClasses,
        totalMethods: totalMethods,
        totalStrings: totalStrings,
      );
    }

    // Fallback if APK not found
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
      totalSizeMB: 0,
      zipFilePath: '',
    );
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
        // Directories are implicit when files within them are added
        await _addDirectoryToArchive(archive, entity.path, rootPath);
      }
    }
  }

  Future<String> _generateReport(AppInfo app, String extractionDir) async {
    final reportFile = File('$extractionDir/report.txt');
    final buffer = StringBuffer();
    buffer.writeln('=== APP EXTRACTION REPORT ===');
    buffer.writeln('App Name: ${app.appName}');
    buffer.writeln('Package: ${app.packageName}');
    buffer.writeln('Version: ${app.versionName ?? "Unknown"} (${app.versionCode ?? "?"})');
    buffer.writeln('Extracted: ${DateTime.now().toIso8601String()}');
    buffer.writeln('');
    buffer.writeln('=== APK INFO ===');
    buffer.writeln('APK Path: ${app.apkPath ?? "Not available"}');
    buffer.writeln('');
    buffer.writeln('=== STRUCTURE ===');
    buffer.writeln('The APK contains compiled resources, layout XMLs,');
    buffer.writeln('drawables, strings, styles, and compiled DEX files.');
    buffer.writeln('');
    buffer.writeln('=== EXTRACTED COMPONENTS ===');
    buffer.writeln('- base.apk: Original APK file');
    buffer.writeln('- ui_dump.json: UI component structure dump');
    buffer.writeln('- resources.json: Resource key-value pairs');
    buffer.writeln('- manifest/: AndroidManifest.xml parsed data');
    buffer.writeln('- dex/: DEX bytecode files');
    buffer.writeln('- res/: Resources (layouts, drawables, values)');
    buffer.writeln('- decompilation/: Decompilation analysis & reports');
    buffer.writeln('');
    buffer.writeln('=== NOTE ===');
    buffer.writeln('This extraction provides the APK structure, resources,');
    buffer.writeln('and UI layout information. The actual Java/Kotlin source');
    buffer.writeln('code is compiled into DEX format and requires');
    buffer.writeln('decompilation tools (like jadx) for full source recovery.');
    buffer.writeln('');
    buffer.writeln('The decompilation/ folder contains analysis of:');
    buffer.writeln('- Obfuscation detection and classification');
    buffer.writeln('- Framework and library detection');
    buffer.writeln('- SDK detection');
    buffer.writeln('- API usage patterns');
    buffer.writeln('- Class and method enumeration');
    buffer.writeln('- String extraction from DEX');
    await reportFile.writeAsString(buffer.toString());
    return reportFile.path;
  }
}
