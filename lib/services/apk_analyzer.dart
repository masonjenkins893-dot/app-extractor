import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import '../models/app_info.dart';

class ApkContentResult {
  final List<String> extractedFiles;
  final List<String> manifestEntries;
  final List<String> dexEntries;
  final List<String> uiLayouts;
  final List<String> assets;
  final List<String> resources;

  ApkContentResult({
    required this.extractedFiles,
    required this.manifestEntries,
    required this.dexEntries,
    required this.uiLayouts,
    required this.assets,
    required this.resources,
  });
}

class ApkAnalyzer {
  /// Extract contents from APK file (APK is a ZIP archive)
  Future<ApkContentResult> extractApkContents(
    String apkPath,
    String outputDir,
  ) async {
    final extractedFiles = <String>[];
    final manifestEntries = <String>[];
    final dexEntries = <String>[];
    final uiLayouts = <String>[];
    final assets = <String>[];
    final resources = <String>[];

    final apkFile = File(apkPath);
    if (!await apkFile.exists()) {
      return ApkContentResult(
        extractedFiles: extractedFiles,
        manifestEntries: manifestEntries,
        dexEntries: dexEntries,
        uiLayouts: uiLayouts,
        assets: assets,
        resources: resources,
      );
    }

    final bytes = await apkFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // Create output directories
    final resDir = '$outputDir/res';
    final assetsDir = '$outputDir/assets';
    final dexDir = '$outputDir/dex';
    final manifestDir = '$outputDir/manifest';
    final rawDir = '$outputDir/raw';
    await Directory(resDir).create(recursive: true);
    await Directory(assetsDir).create(recursive: true);
    await Directory(dexDir).create(recursive: true);
    await Directory(manifestDir).create(recursive: true);
    await Directory(rawDir).create(recursive: true);

    for (final file in archive) {
      if (file.isFile) {
        final data = file.content as List<int>;
        final filePath = '$outputDir/${file.name}';

        // Write the file
        final outFile = File(filePath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(List<int>.from(data));
        extractedFiles.add(file.name);

        // Categorize
        if (file.name == 'AndroidManifest.xml') {
          manifestEntries.add('AndroidManifest.xml (compiled)');
          manifestEntries.add('Type: Compiled XML');
          manifestEntries.add('Contains: Activities, Services, Permissions, Receivers');
          // Try to extract readable strings from compiled manifest
          final strings = _extractBinaryXmlStrings(data);
          if (strings.isNotEmpty) {
            manifestEntries.add('Readable strings: ${strings.take(20).join(", ")}');
          }
          // Also save a decoded version
          await _saveDecodedManifest(data, manifestDir);
        } else if (file.name.startsWith('res/layout/')) {
          final layoutName = file.name.split('/').last;
          uiLayouts.add(layoutName);
          if (layoutName.endsWith('.xml')) {
            final strings = _extractXmlStrings(data);
            final layoutInfo = _parseLayoutInfo(layoutName, data, strings);
            uiLayouts.add(layoutInfo);
          }
        } else if (file.name.startsWith('res/drawable') ||
            file.name.startsWith('res/mipmap') ||
            file.name.startsWith('res/color')) {
          final resName = file.name.split('/').last;
          resources.add(resName);
        } else if (file.name.startsWith('res/values/')) {
          final valuesFile = file.name.split('/').last;
          if (valuesFile.endsWith('.xml')) {
            final strings = _extractXmlStrings(data);
            final valueInfo = _parseValuesFile(valuesFile, data, strings);
            resources.add(valueInfo);
          }
        } else if (file.name.startsWith('res/')) {
          final resName = file.name.split('/').last;
          resources.add(resName);
        } else if (file.name.startsWith('assets/')) {
          final assetName = file.name.replaceFirst('assets/', '');
          assets.add(assetName);
        } else if (file.name.endsWith('.dex')) {
          dexEntries.add('${file.name} (${data.length} bytes)');
          dexEntries.add('Classes.dex contains compiled bytecode');
        } else if (file.name.endsWith('.arsc')) {
          resources.add('resources.arsc (${data.length} bytes)');
          resources.add('Compiled resource table');
        }
      }
    }

    return ApkContentResult(
      extractedFiles: extractedFiles,
      manifestEntries: manifestEntries,
      dexEntries: dexEntries,
      uiLayouts: uiLayouts,
      assets: assets,
      resources: resources,
    );
  }

  /// Generate a comprehensive UI dump
  Future<Map<String, dynamic>> generateUiDump(AppInfo app, String outputDir) async {
    final uiDump = <String, dynamic>{};
    uiDump['app_name'] = app.appName;
    uiDump['package_name'] = app.packageName;
    uiDump['version'] = '${app.versionName ?? "unknown"} (${app.versionCode ?? "?"})';
    uiDump['extraction_time'] = DateTime.now().toIso8601String();

    // Scan extracted res/layout directory
    final layoutDir = Directory('$outputDir/res/layout');
    final layouts = <Map<String, dynamic>>[];

    if (await layoutDir.exists()) {
      await for (final file in layoutDir.list()) {
        if (file is File && file.path.endsWith('.xml')) {
          final data = await file.readAsBytes();
          final strings = _extractXmlStrings(data);
          final layoutMap = <String, dynamic>{
            'file': file.path.split('/').last,
            'type': 'layout',
            'size_bytes': await file.length(),
            'text_strings': strings.take(30).toList(),
            'has_views': data.toString().contains('layout_width') ||
                data.toString().contains('layout_height'),
          };
          layouts.add(layoutMap);
        }
      }
    }

    // Scan menu directory
    final menuDir = Directory('$outputDir/res/menu');
    final menus = <Map<String, dynamic>>[];
    if (await menuDir.exists()) {
      await for (final file in menuDir.list()) {
        if (file is File && file.path.endsWith('.xml')) {
          menus.add({
            'file': file.path.split('/').last,
            'type': 'menu',
            'size_bytes': await file.length(),
          });
        }
      }
    }

    // Scan drawable directory
    final drawableDir = Directory('$outputDir/res/drawable');
    int drawableCount = 0;
    if (await drawableDir.exists()) {
      drawableCount = await Directory(drawableDir.path).list().length;
    }

    // Count all drawable variants
    int totalDrawables = 0;
    final resDir = Directory('$outputDir/res');
    if (await resDir.exists()) {
      await for (final entity in resDir.list()) {
        if (entity is Directory &&
            (entity.path.contains('drawable') || entity.path.contains('mipmap'))) {
          totalDrawables += await Directory(entity.path).list().length;
        }
      }
    }

    uiDump['layouts'] = layouts;
    uiDump['layouts_count'] = layouts.length;
    uiDump['menus'] = menus;
    uiDump['menus_count'] = menus.length;
    uiDump['drawables'] = drawableCount;
    uiDump['total_drawables'] = totalDrawables;

    // Scan values files
    final valuesDir = Directory('$outputDir/res/values');
    final valuesInfo = <Map<String, dynamic>>[];
    if (await valuesDir.exists()) {
      await for (final file in valuesDir.list()) {
        if (file is File && file.path.endsWith('.xml')) {
          final data = await file.readAsBytes();
          final strings = _extractXmlStrings(data);
          valuesInfo.add({
            'file': file.path.split('/').last,
            'type': 'values',
            'strings_count': strings.length,
            'sample_strings': strings.take(10).toList(),
          });
        }
      }
    }
    uiDump['values_files'] = valuesInfo;

    // Extract resource IDs
    uiDump['resource_summary'] = await _summarizeResources(outputDir);

    // Save the dump
    final dumpFile = File('$outputDir/ui_dump.json');
    await dumpFile.writeAsString(jsonEncode(uiDump));

    return uiDump;
  }

  /// Extract resource values
  Future<Map<String, dynamic>> extractResourceValues(
    AppInfo app,
    String outputDir,
  ) async {
    final resources = <String, dynamic>{};
    resources['app'] = app.appName;
    resources['package'] = app.packageName;

    // Extract all string resources
    final stringValues = <String, List<String>>{};
    final styleValues = <String, List<String>>{};
    final colorValues = <String, List<String>>{};
    final dimenValues = <String, List<String>>{};

    final valuesDir = Directory('$outputDir/res/values');
    if (await valuesDir.exists()) {
      await for (final file in valuesDir.list()) {
        if (file is File && file.path.endsWith('.xml')) {
          final fileName = file.path.split('/').last;
          final data = await file.readAsBytes();
          final strings = _extractXmlStrings(data);

          if (fileName.contains('strings')) {
            stringValues[fileName] = strings;
          } else if (fileName.contains('styles') || fileName.contains('themes')) {
            styleValues[fileName] = strings;
          } else if (fileName.contains('colors')) {
            colorValues[fileName] = strings;
          } else if (fileName.contains('dimens') || fileName.contains('sizes')) {
            dimenValues[fileName] = strings;
          }
        }
      }
    }

    resources['strings'] = stringValues;
    resources['styles'] = styleValues;
    resources['colors'] = colorValues;
    resources['dimens'] = dimenValues;

    final resFile = File('$outputDir/resources.json');
    await resFile.writeAsString(jsonEncode(resources));

    return resources;
  }

  /// Extract readable strings from binary XML
  List<String> _extractBinaryXmlStrings(List<int> data) {
    final strings = <String>[];
    final byteData = Uint8List.fromList(data);

    // Simple heuristic: find ASCII/UTF-8 readable sequences
    final buffer = StringBuffer();
    for (int i = 0; i < byteData.length; i++) {
      if (byteData[i] >= 0x20 && byteData[i] <= 0x7E) {
        buffer.writeCharCode(byteData[i]);
      } else if (buffer.length > 3) {
        final str = buffer.toString().trim();
        if (str.isNotEmpty && !_isNoise(str)) {
          strings.add(str);
        }
        buffer.clear();
      } else {
        buffer.clear();
      }
    }
    return strings.toSet().toList().take(50).toList();
  }

  /// Extract strings from XML data
  List<String> _extractXmlStrings(List<int> data) {
    final text = _safeDecode(data);
    final strings = <String>[];
    final regex = RegExp(r'>([^<]{2,})<');
    for (final match in regex.allMatches(text)) {
      final value = match.group(1)?.trim() ?? '';
      if (value.isNotEmpty && value.length < 200) {
        strings.add(value);
      }
    }
    return strings.toSet().toList();
  }

  String _safeDecode(List<int> data) {
    try {
      return utf8.decode(data, allowMalformed: true);
    } catch (_) {
      return String.fromCharCodes(data.where((b) => b < 128));
    }
  }

  bool _isNoise(String str) {
    if (str.length < 4) return true;
    // Check if mostly non-alpha characters
    final alphaCount = str.split('').where((c) => c.codeUnitAt(0) >= 0x20 && c.codeUnitAt(0) <= 0x7E).length;
    return alphaCount / str.length < 0.5;
  }

  String _parseLayoutInfo(String name, List<int> data, List<String> strings) {
    final text = _safeDecode(data);
    final views = <String>[];

    if (text.contains('LinearLayout')) views.add('LinearLayout');
    if (text.contains('RelativeLayout')) views.add('RelativeLayout');
    if (text.contains('ConstraintLayout')) views.add('ConstraintLayout');
    if (text.contains('FrameLayout')) views.add('FrameLayout');
    if (text.contains('RecyclerView')) views.add('RecyclerView');
    if (text.contains('ListView')) views.add('ListView');
    if (text.contains('TextView')) views.add('TextView');
    if (text.contains('ImageView')) views.add('ImageView');
    if (text.contains('Button')) views.add('Button');
    if (text.contains('EditText')) views.add('EditText');
    if (text.contains('Toolbar')) views.add('Toolbar');
    if (text.contains('ScrollView')) views.add('ScrollView');

    return '$name: Views=[${views.join(", ")}], Strings=${strings.length}';
  }

  String _parseValuesFile(String name, List<int> data, List<String> strings) {
    return '$name: ${strings.length} strings';
  }

  Future<Map<String, dynamic>> _summarizeResources(String outputDir) async {
    return {
      'layout_files': await _countFiles('$outputDir/res/layout'),
      'drawable_files': await _countFilesGlob('$outputDir/res', 'drawable'),
      'mipmap_files': await _countFilesGlob('$outputDir/res', 'mipmap'),
      'values_files': await _countFiles('$outputDir/res/values'),
      'anim_files': await _countFilesGlob('$outputDir/res', 'anim'),
      'menu_files': await _countFilesGlob('$outputDir/res', 'menu'),
      'xml_files': await _countFilesGlob('$outputDir/res', 'xml'),
      'raw_files': await _countFilesGlob('$outputDir/res', 'raw'),
      'asset_files': await _countFiles('$outputDir/assets'),
    };
  }

  Future<int> _countFiles(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return 0;
      return await dir.list().length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _countFilesGlob(String baseDir, String pattern) async {
    int count = 0;
    try {
      final base = Directory(baseDir);
      if (!await base.exists()) return 0;
      await for (final entity in base.list()) {
        if (entity is Directory && entity.path.contains(pattern)) {
          count += await Directory(entity.path).list().length;
        }
      }
    } catch (_) {}
    return count;
  }

  Future<void> _saveDecodedManifest(List<int> data, String manifestDir) async {
    final text = _safeDecode(data);
    final lines = text.split('\n');
    final readableLines = <String>[];

    // Extract readable lines
    for (final line in lines) {
      if (line.trim().length > 2 && line.trim().length < 300) {
        readableLines.add(line.trim());
      }
    }

    // Also try to find common Android manifest patterns
    final manifestData = <String, dynamic>{
      'original_bytes': data.length,
      'readable_content': readableLines.take(50).toList(),
      'string_count': readableLines.length,
      'contains': {
        'activity': text.contains('activity'),
        'service': text.contains('service'),
        'receiver': text.contains('receiver'),
        'permission': text.contains('permission'),
        'intent_filter': text.contains('intent-filter'),
        'meta_data': text.contains('meta-data'),
        'provider': text.contains('provider'),
      },
    };

    final manifestFile = File('$manifestDir/manifest_info.json');
    await manifestFile.writeAsString(jsonEncode(manifestData));
  }
}
