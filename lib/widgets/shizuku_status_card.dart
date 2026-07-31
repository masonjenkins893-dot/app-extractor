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

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    setState(() => _isChecking = true);

    final available = await _shizuku.isShizukuAvailable();
    setState(() {
      _isAvailable = available;
      _isChecking = false;
    });

    if (available) {
      final hasPerm = await _shizuku.hasPermission();
      setState(() {
        _hasPermission = hasPerm;
      });
      if (hasPerm) {
        widget.onConnected();
      }
    }
  }

  Future<void> _requestPermission() async {
    setState(() => _isRequesting = true);

    final granted = await _shizuku.requestPermission();
    setState(() {
      _hasPermission = granted;
      _isRequesting = false;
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
                    Text(
                      'Shizuku / ADB',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _getStatusText(),
                      style: TextStyle(
                        color: _getSubtextColor(),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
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
            _buildLoadingIndicator(),
        ],
      ),
    );
  }

  String _getStatusText() {
    if (_isChecking) return 'Checking Shizuku status...';
    if (!_isAvailable) return 'Shizuku not detected';
    if (!_hasPermission) return 'Connected - Permission needed';
    return 'Connected with full access';
  }

  Color _getSubtextColor() {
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
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {
          // Open Shizuku guide
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Please install Shizuku from Play Store and start the server via ADB or root.',
              ),
              backgroundColor: Colors.orange[800],
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'OK',
                textColor: Colors.white,
                onPressed: () {},
              ),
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
