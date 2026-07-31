import 'package:flutter/material.dart';

class ExtractionProgress extends StatefulWidget {
  final String appName;
  final Future<void> Function() onExtract;
  final void Function(String message)? onProgress;

  const ExtractionProgress({
    super.key,
    required this.appName,
    required this.onExtract,
    this.onProgress,
  });

  @override
  State<ExtractionProgress> createState() => _ExtractionProgressState();
}

class _ExtractionProgressState extends State<ExtractionProgress> {
  bool _isExtracting = false;
  double _progress = 0;
  String _status = '';
  bool _isComplete = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startExtraction();
  }

  void _startExtraction() async {
    setState(() {
      _isExtracting = true;
      _status = 'Initializing extraction...';
      _progress = 0;
    });

    try {
      await _simulateProgress();
      await widget.onExtract();

      setState(() {
        _isExtracting = false;
        _isComplete = true;
        _progress = 100;
        _status = 'Extraction complete!';
      });
    } catch (e) {
      setState(() {
        _isExtracting = false;
        _error = e.toString();
        _status = 'Extraction failed';
      });
    }
  }

  Future<void> _simulateProgress() async {
    final stages = [
      {'msg': 'Scanning APK file...', 'prog': 10.0},
      {'msg': 'Extracting resources...', 'prog': 25.0},
      {'msg': 'Analyzing layouts...', 'prog': 40.0},
      {'msg': 'Parsing manifest...', 'prog': 55.0},
      {'msg': 'Extracting assets...', 'prog': 70.0},
      {'msg': 'Generating UI dump...', 'prog': 85.0},
      {'msg': 'Creating ZIP archive...', 'prog': 95.0},
    ];

    for (final stage in stages) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        setState(() {
          _status = stage['msg'] as String;
          _progress = stage['prog'] as double;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Status icon
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _isComplete
                  ? Colors.green.withOpacity(0.1)
                  : _error != null
                      ? Colors.red.withOpacity(0.1)
                      : Colors.blue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isComplete
                  ? Icons.check_circle
                  : _error != null
                      ? Icons.error
                      : Icons.sync,
              size: 32,
              color: _isComplete
                  ? Colors.green
                  : _error != null
                      ? Colors.red
                      : Colors.blue,
            ),
          ),
          const SizedBox(height: 16),

          // Title
          Text(
            _error != null ? 'Extraction Failed' : (_isComplete ? 'Ready!' : 'Extracting...'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),

          // Subtitle
          Text(
            widget.appName,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),

          // Progress bar
          if (!_isComplete && _error == null)
            Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress / 100,
                    backgroundColor: Colors.grey[800],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _isExtracting ? Colors.blue : Colors.green,
                    ),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _status,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),

          // Error message
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => setState(() {
                _error = null;
                _isComplete = false;
              }),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
          ],

          // Success state
          if (_isComplete) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check, size: 16, color: Colors.green[400]),
                const SizedBox(width: 8),
                Text(
                  'All components extracted successfully',
                  style: TextStyle(
                    color: Colors.green[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
