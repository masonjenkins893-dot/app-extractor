import 'package:shizuku_api/shizuku_api.dart';

class ShizukuService {
  final ShizukuApi _api = ShizukuApi();
  bool _isConnected = false;
  bool _hasPerm = false;

  /// Check if Shizuku server is running
  Future<bool> isShizukuAvailable() async {
    try {
      // Try pingBinder first
      final pingResult = await _api.pingBinder();
      if (pingResult == true) {
        _isConnected = true;
        return true;
      }
      // If pingBinder returns null or false, try running a simple command
      // as a fallback test - if it succeeds, Shizuku is available
      try {
        final testCmd = await _api.runCommand('echo shizuku_test');
        if (testCmd != null && testCmd.contains('shizuku_test')) {
          _isConnected = true;
          return true;
        }
      } catch (_) {
        // Fallback failed too
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Check if we have Shizuku permission
  Future<bool> hasPermission() async {
    if (!_isConnected) {
      final available = await isShizukuAvailable();
      if (!available) return false;
    }
    try {
      final result = await _api.checkPermission();
      if (result == true) {
        _hasPerm = true;
        return true;
      }
      // Fallback: try to get our own UID which requires permission
      try {
        final uidResult = await _api.runCommand('id');
        if (uidResult != null && uidResult.isNotEmpty) {
          _hasPerm = true;
          return true;
        }
      } catch (_) {}
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Request Shizuku permission
  Future<bool> requestPermission() async {
    try {
      final result = await _api.requestPermission();
      if (result == true) {
        _hasPerm = true;
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Run a shell command via Shizuku
  Future<String> runShellCommand(String command) async {
    try {
      final result = await _api.runCommand(command);
      return result ?? '';
    } catch (e) {
      throw Exception('Shizuku command failed: $e');
    }
  }

  /// Get app data directory path via ADB
  Future<String> getAppDataDir(String packageName) async {
    final result = await runShellCommand('dumpsys package $packageName | grep "dataDir"');
    final match = RegExp(r'dataDir=(.*)').firstMatch(result);
    return match?.group(1) ?? '';
  }

  /// Get app native library directory
  Future<String> getNativeLibraryDir(String packageName) async {
    final result = await runShellCommand('dumpsys package $packageName | grep "nativeLibraryDir"');
    final match = RegExp(r'nativeLibraryDir=(.*)').firstMatch(result);
    return match?.group(1) ?? '';
  }

  /// List files in app data directory
  Future<List<String>> listAppData(String packageName) async {
    final dataDir = await getAppDataDir(packageName);
    if (dataDir.isEmpty) return [];

    final result = await runShellCommand('ls -la $dataDir 2>/dev/null');
    return result.split('\n').where((line) => line.trim().isNotEmpty).toList();
  }

  /// Get complete dumpsys info for an app
  Future<String> getDumpsysInfo(String packageName) async {
    return await runShellCommand('dumpsys package $packageName');
  }

  /// Get activities info
  Future<String> getActivities(String packageName) async {
    final result = await runShellCommand(
      'dumpsys package $packageName | grep -A2 "Activity"',
    );
    return result;
  }

  /// Get permissions granted to the app
  Future<List<String>> getGrantedPermissions(String packageName) async {
    final result = await runShellCommand(
      'dumpsys package $packageName | grep "granted=true"',
    );
    return result
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && l.contains('.'))
        .toList();
  }

  /// Get the APK path and split APKs
  Future<List<String>> getAllApkPaths(String packageName) async {
    final result = await runShellCommand(
      'dumpsys package $packageName | grep "codePath\\|resourcePath"',
    );
    final paths = <String>[];
    final matches = RegExp(r'(codePath|resourcePath)=([^\s]+)').allMatches(result);
    for (final match in matches) {
      paths.add(match.group(2)!);
    }
    return paths.toSet().toList();
  }

  /// Get full app info dump including components
  Future<Map<String, dynamic>> getFullAppInfo(String packageName) async {
    final info = <String, dynamic>{};

    // Basic package info
    info['package'] = packageName;
    info['timestamp'] = DateTime.now().toIso8601String();

    // Get dumpsys output
    final dumpsys = await getDumpsysInfo(packageName);
    info['dumpsys_raw'] = dumpsys.length > 10000 ? '${dumpsys.substring(0, 10000)}...' : dumpsys;

    // Extract key fields
    info['data_dir'] = await getAppDataDir(packageName);
    info['native_lib_dir'] = await getNativeLibraryDir(packageName);
    info['apk_paths'] = await getAllApkPaths(packageName);
    info['permissions'] = await getGrantedPermissions(packageName);

    // Get activities
    final activitiesResult = await runShellCommand(
      'dumpsys package $packageName | grep "ActivityRecord\\|android:name=" | head -50',
    );
    info['activities_raw'] = activitiesResult;

    // Get services
    final servicesResult = await runShellCommand(
      'dumpsys package $packageName | grep "ServiceRecord\\|android:name=" | head -30',
    );
    info['services_raw'] = servicesResult;

    // Get receivers
    final receiversResult = await runShellCommand(
      'dumpsys package $packageName | grep "ReceiverRecord\\|android:name=" | head -30',
    );
    info['receivers_raw'] = receiversResult;

    // Get providers
    final providersResult = await runShellCommand(
      'dumpsys package $packageName | grep "ProviderRecord\\|android:authorities=" | head -20',
    );
    info['providers_raw'] = providersResult;

    // Get declared activities from manifest
    final manifestActivities = await runShellCommand(
      "dumpsys package $packageName | grep -E '^[ ]+[0-9a-f]+ [a-zA-Z]"
    );
    info['manifest_components'] = manifestActivities;

    return info;
  }

  /// Extract data directory contents (requires Shizuku/root)
  Future<String> copyAppDataDir(String packageName, String outputPath) async {
    final dataDir = await getAppDataDir(packageName);
    if (dataDir.isEmpty) {
      return 'Error: Could not find data directory';
    }

    // Create output directory
    await runShellCommand('mkdir -p $outputPath');

    // Copy shared prefs
    await runShellCommand(
      'cat $dataDir/shared_prefs/*.xml > $outputPath/shared_prefs.xml 2>/dev/null',
    );

    // Copy databases
    await runShellCommand(
      'cp -r $dataDir/databases/ $outputPath/databases/ 2>/dev/null',
    );

    // Copy files
    await runShellCommand(
      'cp -r $dataDir/files/ $outputPath/files/ 2>/dev/null',
    );

    // Copy cache
    await runShellCommand(
      'cp -r $dataDir/cache/ $outputPath/cache/ 2>/dev/null',
    );

    return 'Data copied to: $outputPath';
  }

  /// Get app's content providers data
  Future<String> queryContentProviders(String packageName) async {
    return await runShellCommand(
      'dumpsys activity providers | grep -A10 "$packageName"',
    );
  }
}
