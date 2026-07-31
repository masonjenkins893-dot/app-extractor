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
  });

  int get totalFiles => extractedFiles.length;
}
