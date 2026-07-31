import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../models/app_info.dart';
import '../models/extraction_result.dart';
import '../services/app_extractor_service.dart';
import '../services/shizuku_extractor_service.dart';
import '../services/shizuku_service.dart';
import '../widgets/extraction_progress.dart';
import '../widgets/extraction_results.dart';
import '../widgets/shizuku_status_card.dart';

class AppDetailScreen extends StatefulWidget {
  final AppInfo app;

  const AppDetailScreen({
    super.key,
    required this.app,
  });

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  final AppExtractorService _extractor = AppExtractorService();
  final ShizukuExtractorService _shizukuExtractor = ShizukuExtractorService();
  final ShizukuService _shizuku = ShizukuService();

  bool _isExtracting = false;
  ExtractionResult? _result;
  bool _isDownloading = false;
  ExtractionMethod _method = ExtractionMethod.normal;
  bool _shizukuReady = false;
  bool _showShizukuSection = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0F1A),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: Text(
          widget.app.appName,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // App info card
            _buildAppInfoCard(),
            const SizedBox(height: 16),

            // Shizuku status card (always visible)
            if (_showShizukuSection) ...[
              ShizukuStatusCard(
                onConnected: () {
                  setState(() => _shizukuReady = true);
                },
              ),
              const SizedBox(height: 16),
            ],

            // Extraction method picker
            _buildMethodPicker(),
            const SizedBox(height: 16),

            // Extraction status
            if (_isExtracting)
              ExtractionProgress(
                appName: widget.app.appName,
                onExtract: _performExtraction,
              ),

            // Results
            if (_result != null && !_isExtracting) ...[
              ExtractionResults(result: _result!),
              const SizedBox(height: 16),
              _buildDownloadButton(),
            ],

            // Start extraction button
            if (!_isExtracting && _result == null) ...[
              const SizedBox(height: 24),
              _buildStartButton(),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildAppInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          // App icon
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue[400]!, Colors.purple[500]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                widget.app.appName.isNotEmpty
                    ? widget.app.appName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            widget.app.appName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.app.packageName,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),

          // Info row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildInfoItem('Version', widget.app.versionName ?? '?'),
              _buildInfoItem('Code', widget.app.versionCode?.toString() ?? '?'),
              _buildInfoItem('Type', widget.app.isSystemApp ? 'System' : 'User'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: Colors.blue[400],
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Widget _buildMethodPicker() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Extraction Method',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),

          // Normal method
          _buildMethodOption(
            ExtractionMethod.normal,
            'Normal Extraction',
            Icons.folder_open,
            'Extract APK, layouts, resources, assets, and manifest',
            Colors.blue,
            'No special permissions needed',
          ),

          const SizedBox(height: 8),

          // Shizuku method
          _buildMethodOption(
            ExtractionMethod.shizuku,
            'Shizuku / ADB Extraction',
            Icons.shield,
            'Deep extraction with app data, dumpsys, databases, shared prefs',
            _shizukuReady ? Colors.green : Colors.orange,
            _shizukuReady
                ? 'Shizuku connected - full access'
                : 'Requires Shizuku app running',
          ),
        ],
      ),
    );
  }

  Widget _buildMethodOption(
    ExtractionMethod method,
    String title,
    IconData icon,
    String description,
    Color color,
    String statusText,
  ) {
    final isSelected = _method == method;
    final isDisabled = method == ExtractionMethod.shizuku && !_shizukuReady;

    return GestureDetector(
      onTap: isDisabled
          ? null
          : () => setState(() {
                _method = method;
                _result = null;
              }),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.black.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.white.withOpacity(0.05),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Radio indicator
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? color : Colors.grey[700]!,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),

            // Icon
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),

            // Text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: isDisabled ? Colors.grey[600] : color,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            // Disabled overlay
            if (isDisabled)
              Icon(Icons.lock_outline, color: Colors.grey[600], size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildStartButton() {
    final isShizuku = _method == ExtractionMethod.shizuku;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => setState(() => _isExtracting = true),
        icon: isShizuku
            ? const Icon(Icons.shield, color: Colors.white)
            : const Icon(Icons.download, color: Colors.white),
        label: Text(
          isShizuku ? 'Extract via Shizuku' : 'Extract App',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isShizuku ? Colors.green[600] : Colors.blue[600],
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildDownloadButton() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isDownloading ? null : _downloadZip,
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_for_offline),
            label: Text(
              _isDownloading ? 'Downloading...' : 'Download ZIP',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[600],
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isDownloading ? null : _shareZip,
            icon: const Icon(Icons.share),
            label: Text(
              'Share ZIP',
              style: TextStyle(
                color: Colors.grey[400],
                fontWeight: FontWeight.w500,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: BorderSide(color: Colors.grey[700]!),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _performExtraction() async {
    if (_method == ExtractionMethod.shizuku) {
      _result = await _shizukuExtractor.extractAppShizuku(widget.app);
    } else {
      _result = await _extractor.extractApp(widget.app);
    }
    setState(() {
      _isExtracting = false;
    });
  }

  Future<void> _downloadZip() async {
    if (_result == null) return;

    setState(() => _isDownloading = true);

    try {
      final externalDir = await getApplicationDocumentsDirectory();
      final downloadsDir = Directory('${externalDir.path}/AppExtractor');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      final zipFile = File(_result!.zipFilePath);
      final suffix = _method == ExtractionMethod.shizuku ? '_shizuku' : '';
      final destFile = File(
        '${downloadsDir.path}/${widget.app.packageName}${suffix}_extracted.zip',
      );

      await zipFile.copy(destFile.path);

      setState(() => _isDownloading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved to: ${destFile.path}'),
            backgroundColor: Colors.green[800],
            duration: const Duration(seconds: 3),
          ),
        );
      }

      // Try to open the file
      await OpenFilex.open(destFile.path);
    } catch (e) {
      setState(() => _isDownloading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Download failed: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
  }

  Future<void> _shareZip() async {
    if (_result == null) return;

    final zipFile = File(_result!.zipFilePath);
    if (!await zipFile.exists()) return;

    await Share.share(
      'Extracted App Data: ${widget.app.appName}\nMethod: ${_method == ExtractionMethod.shizuku ? "Shizuku/ADB" : "Normal"}\nFile: ${zipFile.path}',
      subject: '${widget.app.appName} - Extracted App Data',
    );
  }
}

enum ExtractionMethod {
  normal,
  shizuku,
}
