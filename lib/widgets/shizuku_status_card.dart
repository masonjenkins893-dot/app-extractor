import 'package:flutter/material.dart';
import '../services/shizuku_service.dart';

class ShizukuStatusCard extends StatefulWidget {
  final VoidCallback onConnected;

  const ShizukuStatusCard({
    super.key,
    required this.onConnected,
  });

  @override
  State<ShizukuStatusCard> createState() => _ShizukuStatusCardState();
}

class _ShizukuStatusCardState extends State<ShizukuStatusCard> {
  final ShizukuService _shizuku = ShizukuService();
  bool _isChecking = true;
  bool _isAvailable = false;
  bool _hasPermission = false;
  bool _isRequesting = false;
  String _statusMessage = 'Checking Shizuku...';

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    setState(() {
      _isChecking = true;
      _statusMessage = 'Checking Shizuku server...';
    });

    // Step 1: Check if Shizuku server is available
    final available = await _shizuku.isShizukuAvailable();
    
    if (!mounted) return;
    
    setState(() {
      _isAvailable = available;
      _statusMessage = available ? 'Shizuku server detected' : 'Shizuku not detected';
      _isChecking = false;
    });

    if (available) {
      // Step 2: Check permission
      setState(() => _statusMessage = 'Checking permission...');
      final hasPerm = await _shizuku.hasPermission();
      
      if (!mounted) return;
      
      setState(() {
        _hasPermission = hasPerm;
        _statusMessage = hasPerm ? 'Connected with full access' : 'Permission not granted yet';
      });
      
      if (hasPerm) {
        widget.onConnected();
      }
    }
  }

  Future<void> _requestPermission() async {
    setState(() {
      _isRequesting = true;
      _statusMessage = 'Requesting permission...';
    });

    final granted = await _shizuku.requestPermission();
    
    if (!mounted) return;
    
    setState(() {
      _hasPermission = granted;
      _isRequesting = false;
      _statusMessage = granted ? 'Connected with full access' : 'Permission denied';
    });

    if (granted) {
      widget.onConnected();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1E1E2E),
            const Color(0xFF252540),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _isAvailable ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _isAvailable ? Icons.shield : Icons.shield_outlined,
                  color: _isAvailable ? Colors.green[400] : Colors.grey[600],
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Shizuku / ADB',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _statusMessage,
                      style: TextStyle(
                        color: _getStatusColor(),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              // Retry button
              if (!_isChecking)
                IconButton(
                  onPressed: _checkStatus,
                  icon: const Icon(Icons.refresh, size: 18),
                  color: Colors.grey[500],
                  tooltip: 'Retry detection',
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Status indicator
          _buildStatusRow(),
          const SizedBox(height: 12),

          // Action button
          if (!_isChecking && !_isAvailable)
            _buildInstallButton()
          else if (!_isChecking && _isAvailable && !_hasPermission)
            _buildRequestButton()
          else if (_isChecking)
            _buildLoadingIndicator()
          else if (_hasPermission)
            _buildConnectedBadge(),
        ],
      ),
    );
  }

  Color _getStatusColor() {
    if (_isChecking) return Colors.grey[500]!;
    if (!_isAvailable) return Colors.red[400]!;
    if (!_hasPermission) return Colors.orange[400]!;
    return Colors.green[400]!;
  }

  Widget _buildStatusRow() {
    return Row(
      children: [
        _buildStatusDot(
          'Shizuku Server',
          _isAvailable,
          _isAvailable ? Colors.green : Colors.red,
        ),
        const SizedBox(width: 16),
        _buildStatusDot(
          'Permission',
          _hasPermission,
          _hasPermission ? Colors.green : Colors.orange,
        ),
      ],
    );
  }

  Widget _buildStatusDot(String label, bool active, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: active ? color : color.withOpacity(0.3),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstallButton() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: const Color(0xFF1E1E2E),
                  title: const Text('Set Up Shizuku', style: TextStyle(color: Colors.white)),
                  content: const Text(
                    'To use Shizuku extraction:\n\n'
                    '1. Install "Shizuku" from Google Play Store\n\n'
                    '2. Start Shizuku via ADB:\n'
                    '   adb shell sh /storage/emulated/0/Android/data/moe.shizuku.privileged.api/start.sh\n\n'
                    '3. Or start with root access\n\n'
                    '4. Come back here and tap retry',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Got it'),
                    ),
                  ],
                ),
              );
            },
            icon: Icon(Icons.info_outline, color: Colors.orange[400]),
            label: Text(
              'How to set up Shizuku',
              style: TextStyle(color: Colors.orange[400]),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              side: BorderSide(color: Colors.orange[400]!, width: 1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequestButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isRequesting ? null : _requestPermission,
        icon: _isRequesting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.login),
        label: Text(
          _isRequesting ? 'Requesting...' : 'Grant Permission',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green[600],
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectedBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle, color: Colors.green[400], size: 18),
          const SizedBox(width: 8),
          Text(
            'Shizuku Connected',
            style: TextStyle(
              color: Colors.green[400],
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blue),
            ),
            SizedBox(width: 8),
            Text(
              'Checking...',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
