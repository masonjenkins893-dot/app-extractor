import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';
import '../models/app_info.dart';

/// Handles decompilation of DEX files even when code is obfuscated.
/// Uses string extraction, class/method enumeration, and pattern analysis
/// to recover meaningful data from obfuscated APKs.
class DecompilationService {
  /// Analyze DEX files and extract meaningful data even from obfuscated code
  Future<Map<String, dynamic>> analyzeDexFiles(String apkPath, String outputDir) async {
    final dexDir = Directory('$outputDir/decompiled');
    await dexDir.create(recursive: true);

    final results = <String, dynamic>{};

    // Extract DEX files from APK
    final dexFiles = await _extractDexFiles(apkPath, dexDir.path);
    results['dex_count'] = dexFiles.length;

    // Analyze each DEX file
    List<String> allClasses = [];
    List<String> allMethods = [];
    List<String> allStrings = [];
    List<String> allPackagePatterns = [];
    List<String> allApiCalls = [];

    for (final dexFile in dexFiles) {
      final analysis = await _analyzeSingleDex(dexFile.path);
      allClasses.addAll(analysis['classes'] as List<String>);
      allMethods.addAll(analysis['methods'] as List<String>);
      allStrings.addAll(analysis['strings'] as List<String>);
      allPackagePatterns.addAll(analysis['package_patterns'] as List<String>);
      allApiCalls.addAll(analysis['api_calls'] as List<String>);
    }

    // Deduplicate
    results['total_classes'] = allClasses.toSet().length;
    results['total_methods'] = allMethods.toSet().length;
    results['total_strings'] = allStrings.toSet().length;

    // Detect obfuscation level
    results['obfuscation_detected'] = _detectObfuscation(allClasses, allMethods);
    results['obfuscation_type'] = _classifyObfuscation(allClasses);

    // Save class list
    final classFile = File('$dexDir/classes.txt');
    await classFile.writeAsString(allClasses.toSet().join('\n'));

    // Save method list
    final methodFile = File('$dexDir/methods.txt');
    await methodFile.writeAsString(allMethods.toSet().join('\n'));

    // Save strings
    final stringFile = File('$dexDir/strings.txt');
    await stringFile.writeAsString(allStrings.toSet().join('\n'));

    // Save package patterns
    final packageFile = File('$dexDir/package_patterns.txt');
    await packageFile.writeAsString(allPackagePatterns.toSet().join('\n'));

    // Save API calls
    final apiFile = File('$dexDir/api_calls.txt');
    await apiFile.writeAsString(allApiCalls.toSet().join('\n'));

    // Detect frameworks and libraries
    results['detected_frameworks'] = _detectFrameworks(allClasses, allMethods);
    results['detected_libraries'] = _detectLibraries(allClasses);

    // Detect third-party SDKs
    results['detected_sdks'] = _detectSDKs(allClasses);

    // Detect permissions from manifest (cross-reference with API calls)
    results['api_usage_patterns'] = _analyzeApiPatterns(allApiCalls);

    // Generate decompiled source stubs
    final sourceDir = '$dexDir/source_stubs';
    await Directory(sourceDir).create(recursive: true);
    await _generateSourceStubs(allClasses, sourceDir);

    // Extract resource-to-code mappings
    results['resource_references'] = await _extractResourceReferences(apkPath, dexDir.path);

    return results;
  }

  /// Extract DEX files from APK
  Future<List<File>> _extractDexFiles(String apkPath, String outputDir) async {
    final dexFiles = <File>[];
    final apkFile = File(apkPath);
    if (!await apkFile.exists()) return dexFiles;

    final bytes = await apkFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    for (final file in archive) {
      if (file.name.endsWith('.dex') || file.name.endsWith('.odex')) {
        final dexPath = '$outputDir/${file.name}';
        final dexFile = File(dexPath);
        await dexFile.writeAsBytes(file.content as List<int>);
        dexFiles.add(dexFile);
      }
    }

    return dexFiles;
  }

  /// Analyze a single DEX file for class/method/string info
  Future<Map<String, dynamic>> _analyzeSingleDex(String dexPath) async {
    final dexFile = File(dexPath);
    final bytes = await dexFile.readAsBytes();

    final classes = <String>[];
    final methods = <String>[];
    final strings = <String>[];
    final packagePatterns = <String>[];
    final apiCalls = <String>[];

    // Extract readable strings from DEX (Dalvik string pool)
    final dexStrings = _extractDexStrings(bytes);
    strings.addAll(dexStrings);

    // Extract class names from string pool
    for (final str in dexStrings) {
      // Class descriptors: Lcom/example/MyClass;
      final classMatch = RegExp(r'^L([^;]+);$').firstMatch(str);
      if (classMatch != null) {
        final className = classMatch.group(1)!.replaceAll('/', '.');
        classes.add(className);

        // Extract package pattern
        final parts = className.split('.');
        if (parts.length >= 2) {
          packagePatterns.add(parts.sublist(0, 2).join('.'));
        }
      }

      // Method references: methodName
      if (str.contains('(') && str.contains(')')) {
        final methodMatch = RegExp(r'^([a-zA-Z_$][\w$]*)\(([^)]*)\)').firstMatch(str);
        if (methodMatch != null) {
          methods.add(str);
        }
      }

      // API calls
      if (str.startsWith('android.') || str.startsWith('java.') ||
          str.startsWith('javax.') || str.startsWith('kotlin.')) {
        apiCalls.add(str);
      }
    }

    return {
      'classes': classes,
      'methods': methods,
      'strings': strings,
      'package_patterns': packagePatterns,
      'api_calls': apiCalls,
    };
  }

  /// Extract strings from DEX binary
  List<String> _extractDexStrings(List<int> bytes) {
    final strings = <String>[];
    final buffer = StringBuffer();

    for (int i = 0; i < bytes.length; i++) {
      final byte = bytes[i];
      if (byte >= 0x20 && byte <= 0x7E) {
        buffer.writeCharCode(byte);
      } else if (buffer.length > 2) {
        final str = buffer.toString();
        // Filter meaningful strings
        if (str.contains('.') || str.startsWith('L') || str.contains('/')) {
          strings.add(str);
        }
        buffer.clear();
      } else {
        buffer.clear();
      }
    }

    return strings.toSet().toList();
  }

  /// Detect if code is obfuscated and how
  String _detectObfuscation(List<String> classes, List<String> methods) {
    int shortNameCount = 0;
    int singleCharClassCount = 0;
    int meaninglessNames = 0;

    for (final cls in classes) {
      final parts = cls.split('.');
      final simpleName = parts.last;
      if (simpleName.length <= 2) singleCharClassCount++;
      if (RegExp(r'^[a-z]$').hasMatch(simpleName)) meaninglessNames++;
    }

    for (final method in methods) {
      final nameMatch = RegExp(r'([a-z]{1,2})\(').firstMatch(method);
      if (nameMatch != null) shortNameCount++;
    }

    if (singleCharClassCount > classes.length * 0.3 || meaninglessNames > classes.length * 0.5) {
      return 'Heavy obfuscation (ProGuard/R8 detected)';
    } else if (shortNameCount > methods.length * 0.3) {
      return 'Moderate obfuscation';
    } else if (classes.any((c) => c.contains('obfuscated') || c.contains('mapping'))) {
      return 'ProGuard mapping detected';
    } else {
      return 'Minimal or no obfuscation';
    }
  }

  /// Classify the type of obfuscation
  String _classifyObfuscation(List<String> classes) {
    bool hasProGuard = classes.any((c) => c.contains('proguard') || c.contains('ProGuard'));
    bool hasR8 = classes.any((c) => c.contains('r8') || c.contains('R8'));
    bool hasDexGuard = classes.any((c) => c.contains('dexguard'));
    bool hasDexProtector = classes.any((c) => c.contains('dexprotector'));
    bool hasAllatori = classes.any((c) => c.contains('allatori'));

    if (hasDexProtector) return 'DexProtector (Native-level protection)';
    if (hasDexGuard) return 'DexGuard (Commercial obfuscation)';
    if (hasAllatori) return 'Allatori (Commercial obfuscation)';
    if (hasR8) return 'R8 (Google\'s shrinker/obfuscator)';
    if (hasProGuard) return 'ProGuard';
    return 'Standard (ProGuard/R8)';
  }

  /// Detect frameworks used by the app
  List<String> _detectFrameworks(List<String> classes, List<String> methods) {
    final frameworks = <String>[];

    if (classes.any((c) => c.contains('io.flutter') || c.contains('flutter'))) {
      frameworks.add('Flutter');
    }
    if (classes.any((c) => c.contains('react') || c.contains('ReactNative'))) {
      frameworks.add('React Native');
    }
    if (classes.any((c) => c.contains('androidx.compose') || c.contains('Compose'))) {
      frameworks.add('Jetpack Compose');
    }
    if (classes.any((c) => c.contains('dagger') || c.contains('Dagger'))) {
      frameworks.add('Dagger (DI)');
    }
    if (classes.any((c) => c.contains('hilt'))) {
      frameworks.add('Hilt (DI)');
    }
    if (classes.any((c) => c.contains('retrofit') || c.contains('Retrofit'))) {
      frameworks.add('Retrofit (Networking)');
    }
    if (classes.any((c) => c.contains('okhttp') || c.contains('OkHttp'))) {
      frameworks.add('OkHttp (Networking)');
    }
    if (classes.any((c) => c.contains('room') || c.contains('androidx.room'))) {
      frameworks.add('Room (Database)');
    }
    if (classes.any((c) => c.contains('firebase'))) {
      frameworks.add('Firebase');
    }
    if (classes.any((c) => c.contains('coil') || c.contains('glide'))) {
      frameworks.add('Image Loading (Coil/Glide)');
    }
    if (classes.any((c) => c.contains('lifecycle') || c.contains('ViewModel'))) {
      frameworks.add('AndroidX Lifecycle');
    }
    if (classes.any((c) => c.contains('gson') || c.contains('Gson'))) {
      frameworks.add('Gson (JSON)');
    }
    if (classes.any((c) => c.contains('coroutines') || c.contains('kotlinx'))) {
      frameworks.add('Kotlin Coroutines');
    }

    return frameworks;
  }

  /// Detect third-party libraries
  List<String> _detectLibraries(List<String> classes) {
    final libs = <String>[];

    if (classes.any((c) => c.contains('com.google.ads') || c.contains('AdMob'))) {
      libs.add('Google AdMob');
    }
    if (classes.any((c) => c.contains('facebook') || c.contains('com.facebook'))) {
      libs.add('Facebook SDK');
    }
    if (classes.any((c) => c.contains('onesignal') || c.contains('OneSignal'))) {
      libs.add('OneSignal (Push)');
    }
    if (classes.any((c) => c.contains('crashlytics') || c.contains('Crashlytics'))) {
      libs.add('Crashlytics');
    }
    if (classes.any((c) => c.contains('analytics') || c.contains('GoogleAnalytics'))) {
      libs.add('Google Analytics');
    }
    if (classes.any((c) => c.contains('stripe') || c.contains('Stripe'))) {
      libs.add('Stripe (Payments)');
    }
    if (classes.any((c) => c.contains('razorpay') || c.contains('Razorpay'))) {
      libs.add('Razorpay (Payments)');
    }
    if (classes.any((c) => c.contains('maps') || c.contains('MapsSDK'))) {
      libs.add('Google Maps');
    }

    return libs;
  }

  /// Detect third-party SDKs
  List<String> _detectSDKs(List<String> classes) {
    final sdks = <String>[];

    if (classes.any((c) => c.contains('com.adjust') || c.contains('Adjust'))) {
      sdks.add('Adjust (Attribution)');
    }
    if (classes.any((c) => c.contains('appsflyer') || c.contains('Appsflyer'))) {
      sdks.add('Appsflyer (Attribution)');
    }
    if (classes.any((c) => c.contains('branch') || c.contains('Branch'))) {
      sdks.add('Branch (Deep Links)');
    }
    if (classes.any((c) => c.contains('exoplayer') || c.contains('ExoPlayer'))) {
      sdks.add('ExoPlayer (Media)');
    }
    if (classes.any((c) => c.contains('lottie'))) {
      sdks.add('Lottie (Animations)');
    }
    if (classes.any((c) => c.contains('mapbox'))) {
      sdks.add('Mapbox (Maps)');
    }

    return sdks;
  }

  /// Analyze API usage patterns
  Map<String, dynamic> _analyzeApiPatterns(List<String> apiCalls) {
    final patterns = <String, int>{};

    for (final call in apiCalls) {
      if (call.contains('network') || call.contains('http') || call.contains('socket')) {
        patterns['network'] = (patterns['network'] ?? 0) + 1;
      }
      if (call.contains('database') || call.contains('sqlite') || call.contains('room')) {
        patterns['database'] = (patterns['database'] ?? 0) + 1;
      }
      if (call.contains('camera') || call.contains('MediaRecorder')) {
        patterns['media'] = (patterns['media'] ?? 0) + 1;
      }
      if (call.contains('location') || call.contains('LocationManager') || call.contains('gps')) {
        patterns['location'] = (patterns['location'] ?? 0) + 1;
      }
      if (call.contains('encrypt') || call.contains('cipher') || call.contains('ssl')) {
        patterns['security'] = (patterns['security'] ?? 0) + 1;
      }
      if (call.contains('notification') || call.contains('NotificationManager')) {
        patterns['notifications'] = (patterns['notifications'] ?? 0) + 1;
      }
      if (call.contains('billing') || call.contains('purchase') || call.contains('IabHelper')) {
        patterns['in_app_purchase'] = (patterns['in_app_purchase'] ?? 0) + 1;
      }
    }

    return patterns;
  }

  /// Generate source code stubs from class analysis
  Future<void> _generateSourceStubs(List<String> classes, String sourceDir) async {
    // Group classes by package
    final packages = <String, List<String>>{};
    for (final cls in classes.toSet()) {
      final parts = cls.split('.');
      if (parts.length >= 2) {
        final pkg = parts.sublist(0, parts.length - 1).join('.');
        packages.putIfAbsent(pkg, () => []).add(parts.last);
      }
    }

    // Generate stub files
    for (final pkg in packages.keys) {
      final pkgDir = '$sourceDir/${pkg.replaceAll('.', '/')}';
      await Directory(pkgDir).create(recursive: true);

      for (final className in packages[pkg]!) {
        // Only generate stubs for non-obfuscated names (length > 2)
        if (className.length > 2 && !RegExp(r'^[a-z]$').hasMatch(className)) {
          final stubFile = File('$pkgDir/${className}_stub.txt');
          final buffer = StringBuffer();
          buffer.writeln('// Decompiled stub (class name may be obfuscated)');
          buffer.writeln('// Package: $pkg');
          buffer.writeln('// Class: $className');
          buffer.writeln('//');
          buffer.writeln('// This is an auto-generated stub based on DEX analysis.');
          buffer.writeln('// Use jadx or dex2jar for full decompilation.');
          buffer.writeln('');
          buffer.writeln('// Detected methods and references:');
          await stubFile.writeAsString(buffer.toString());
        }
      }
    }
  }

  /// Extract resource-to-code reference mappings
  Future<Map<String, dynamic>> _extractResourceReferences(String apkPath, String dexDir) async {
    final apkFile = File(apkPath);
    if (!await apkFile.exists()) return {};

    final bytes = await apkFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final references = <String, List<String>>{};

    // Look for R class references in DEX files
    for (final file in archive) {
      if (file.name.endsWith('.dex')) {
        final content = file.content as List<int>;
        final contentStr = String.fromCharCodes(content.where((b) => b < 128));

        // Find R class references
        final rClassMatches = RegExp(r'(\w+)\.R\$([\w$]+)').allMatches(contentStr);
        for (final match in rClassMatches) {
          final type = match.group(2) ?? '';
          references.putIfAbsent(type, () => []);
        }
      }
    }

    return references;
  }

  /// Full decompilation pipeline for obfuscated apps
  Future<Map<String, dynamic>> fullDecompile(AppInfo app, String apkPath, String outputDir) async {
    final decompileDir = '$outputDir/decompilation';
    await Directory(decompileDir).create(recursive: true);

    final results = <String, dynamic>{};

    // Step 1: Analyze DEX
    results['dex_analysis'] = await analyzeDexFiles(apkPath, decompileDir);

    // Step 2: Extract all resources with decoded names
    results['resource_analysis'] = await _analyzeResources(apkPath, decompileDir);

    // Step 3: Generate comprehensive report
    final report = _generateDecompilationReport(app, results);
    final reportFile = File('$decompileDir/decompilation_report.txt');
    await reportFile.writeAsString(report);

    results['report_path'] = reportFile.path;

    return results;
  }

  Future<Map<String, dynamic>> _analyzeResources(String apkPath, String decompileDir) async {
    final apkFile = File(apkPath);
    if (!await apkFile.exists()) return {};

    final bytes = await apkFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final resourceInfo = <String, dynamic>{
      'total_files': archive.length,
      'layout_count': 0,
      'drawable_count': 0,
      'string_resources': <String>[],
      'style_resources': <String>[],
      'color_resources': <String>[],
    };

    // Save extracted resources
    final resDir = '$decompileDir/resources';
    await Directory(resDir).create(recursive: true);

    for (final file in archive) {
      if (file.isFile) {
        // Save the file
        final filePath = '$resDir/${file.name}';
        final dir = Directory(filePath).parent;
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        await File(filePath).writeAsBytes(file.content as List<int>);

        // Count types
        if (file.name.contains('res/layout/')) {
          resourceInfo['layout_count'] = (resourceInfo['layout_count'] as int) + 1;
        } else if (file.name.contains('res/drawable')) {
          resourceInfo['drawable_count'] = (resourceInfo['drawable_count'] as int) + 1;
        }

        // Extract strings from values files
        if (file.name.contains('res/values/') && file.name.endsWith('.xml')) {
          final content = String.fromCharCodes(
            (file.content as List<int>).where((b) => b < 128),
          );
          final stringMatches = RegExp(r'<string name="([^"]+)">([^<]*)</string>').allMatches(content);
          for (final match in stringMatches) {
            (resourceInfo['string_resources'] as List<String>).add(
              '${match.group(1)}: ${match.group(2)}',
            );
          }
          final styleMatches = RegExp(r'<style name="([^"]+)"').allMatches(content);
          for (final match in styleMatches) {
            (resourceInfo['style_resources'] as List<String>).add(match.group(1)!);
          }
          final colorMatches = RegExp(r'<color name="([^"]+)">').allMatches(content);
          for (final match in colorMatches) {
            (resourceInfo['color_resources'] as List<String>).add(match.group(1)!);
          }
        }
      }
    }

    return resourceInfo;
  }

  String _generateDecompilationReport(AppInfo app, Map<String, dynamic> results) {
    final buffer = StringBuffer();
    buffer.writeln('=== DECOMPILATION ANALYSIS REPORT ===');
    buffer.writeln('App: ${app.appName}');
    buffer.writeln('Package: ${app.packageName}');
    buffer.writeln('Date: ${DateTime.now().toIso8601String()}');
    buffer.writeln('');

    final dexAnalysis = results['dex_analysis'] as Map<String, dynamic>? ?? {};
    buffer.writeln('=== DEX ANALYSIS ===');
    buffer.writeln('DEX Files: ${dexAnalysis['dex_count'] ?? 0}');
    buffer.writeln('Total Classes: ${dexAnalysis['total_classes'] ?? 0}');
    buffer.writeln('Total Methods: ${dexAnalysis['total_methods'] ?? 0}');
    buffer.writeln('Total Strings: ${dexAnalysis['total_strings'] ?? 0}');
    buffer.writeln('');

    buffer.writeln('=== OBFUSCATION ANALYSIS ===');
    buffer.writeln('Detected: ${dexAnalysis['obfuscation_detected'] ?? "Unknown"}');
    buffer.writeln('Type: ${dexAnalysis['obfuscation_type'] ?? "Unknown"}');
    buffer.writeln('');

    final frameworks = dexAnalysis['detected_frameworks'] as List<String>? ?? [];
    if (frameworks.isNotEmpty) {
      buffer.writeln('=== DETECTED FRAMEWORKS ===');
      for (final fw in frameworks) {
        buffer.writeln('- $fw');
      }
      buffer.writeln('');
    }

    final libs = dexAnalysis['detected_libraries'] as List<String>? ?? [];
    if (libs.isNotEmpty) {
      buffer.writeln('=== DETECTED LIBRARIES ===');
      for (final lib in libs) {
        buffer.writeln('- $lib');
      }
      buffer.writeln('');
    }

    final sdks = dexAnalysis['detected_sdks'] as List<String>? ?? [];
    if (sdks.isNotEmpty) {
      buffer.writeln('=== DETECTED SDKs ===');
      for (final sdk in sdks) {
        buffer.writeln('- $sdk');
      }
      buffer.writeln('');
    }

    final apiUsage = dexAnalysis['api_usage_patterns'] as Map<String, dynamic>? ?? {};
    if (apiUsage.isNotEmpty) {
      buffer.writeln('=== API USAGE PATTERNS ===');
      apiUsage.forEach((key, value) {
        buffer.writeln('$key: $value references');
      });
      buffer.writeln('');
    }

    buffer.writeln('=== HOW TO DECOMPILE FURTHER ===');
    buffer.writeln('For full decompilation of obfuscated code, use:');
    buffer.writeln('1. jadx: java -jar jadx.jar app.apk -d output_dir');
    buffer.writeln('2. dex2jar + jd-gui for JAR conversion');
    buffer.writeln('3. ProGuard mapping file (if available) for name recovery');
    buffer.writeln('');
    buffer.writeln('Note: Even with obfuscation, resources, layouts, and');
    buffer.writeln('manifest data remain readable. Only class/method names');
    buffer.writeln('and string literals are affected by obfuscation.');

    return buffer.toString();
  }
}
