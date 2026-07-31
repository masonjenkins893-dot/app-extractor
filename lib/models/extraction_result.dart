class ExtractionResult {
  final String appName;
  final String packageName;
  final DateTime extractionTime;
  final List<String> extractedFiles;
  final List<String> uiLayouts;
  final List<String> assets;
  final List<String> resources;
  final List<String> manifestInfo;
  final List<String> dexInfo;
  final double totalSizeMB;
  final String zipFilePath;

  // Decompilation data
  final Map<String, dynamic>? decompilationData;
  final String? obfuscationLevel;
  final List<String>? detectedFrameworks;
  final List<String>? detectedLibraries;
  final List<String>? detectedSDKs;
  final int? totalClasses;
  final int? totalMethods;
  final int? totalStrings;

  ExtractionResult({
    required this.appName,
    required this.packageName,
    required this.extractionTime,
    required this.extractedFiles,
    required this.uiLayouts,
    required this.assets,
    required this.resources,
    required this.manifestInfo,
    required this.dexInfo,
    required this.totalSizeMB,
    required this.zipFilePath,
    this.decompilationData,
    this.obfuscationLevel,
    this.detectedFrameworks,
    this.detectedLibraries,
    this.detectedSDKs,
    this.totalClasses,
    this.totalMethods,
    this.totalStrings,
  });

  int get totalFiles => extractedFiles.length;
}
