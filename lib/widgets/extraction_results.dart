import 'package:flutter/material.dart';
import '../models/extraction_result.dart';

class ExtractionResults extends StatelessWidget {
  final ExtractionResult result;

  const ExtractionResults({
    super.key,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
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
          // Header
          Row(
            children: [
              Icon(Icons.analytics, color: Colors.blue[400], size: 20),
              const SizedBox(width: 8),
              Text(
                'Extraction Results',
                style: TextStyle(
                  color: Colors.blue[400],
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Stats grid
          _buildStatsGrid(),
          const SizedBox(height: 16),

          // Obfuscation status
          if (result.obfuscationLevel != null) ...[
            _buildObfuscationCard(),
            const SizedBox(height: 12),
          ],

          // Categories
          _buildCategorySection('UI Layouts', Icons.dashboard, result.uiLayouts, Colors.purple),
          const SizedBox(height: 8),
          _buildCategorySection('Resources', Icons.palette, result.resources, Colors.teal),
          const SizedBox(height: 8),
          _buildCategorySection('Assets', Icons.folder, result.assets, Colors.amber),
          const SizedBox(height: 8),
          _buildCategorySection('Manifest', Icons.description, result.manifestInfo, Colors.blue),
          const SizedBox(height: 8),
          _buildCategorySection('DEX Info', Icons.code, result.dexInfo, Colors.green),

          // Detected frameworks
          if (result.detectedFrameworks != null &&
              result.detectedFrameworks!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildDetectedSection('Frameworks', Icons.widgets, Colors.blue, result.detectedFrameworks!),
          ],

          // Detected libraries
          if (result.detectedLibraries != null &&
              result.detectedLibraries!.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildDetectedSection('Libraries', Icons.library_books, Colors.purple, result.detectedLibraries!),
          ],

          // Detected SDKs
          if (result.detectedSDKs != null &&
              result.detectedSDKs!.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildDetectedSection('SDKs', Icons.extension, Colors.orange, result.detectedSDKs!),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard('Files', result.totalFiles.toString(), Icons.insert_drive_file, Colors.blue),
        _buildStatCard('Classes', '${result.totalClasses ?? 0}', Icons.code, Colors.purple),
        _buildStatCard('Methods', '${result.totalMethods ?? 0}', Icons.functions, Colors.teal),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildObfuscationCard() {
    final isObfuscated = result.obfuscationLevel!.toLowerCase().contains('heavy') ||
        result.obfuscationLevel!.toLowerCase().contains('moderate');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isObfuscated ? Colors.orange.withOpacity(0.1) : Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isObfuscated ? Colors.orange.withOpacity(0.3) : Colors.green.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isObfuscated ? Icons.lock : Icons.lock_open,
            color: isObfuscated ? Colors.orange[400] : Colors.green[400],
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isObfuscated ? 'Obfuscated Code Detected' : 'Minimal Obfuscation',
                  style: TextStyle(
                    color: isObfuscated ? Colors.orange[300] : Colors.green[300],
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  result.obfuscationLevel!,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectedSection(String title, IconData icon, Color color, List<String> items) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 8),
              Text(
                'Detected $title',
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySection(
    String title,
    IconData icon,
    List<String> items,
    Color color,
  ) {
    return ExpansionTile(
      iconColor: color,
      collapsedIconColor: color,
      title: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(
            '$title (${items.length})',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      children: items.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: Text(
                  'No items found',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ),
            ]
          : items
              .take(10)
              .map((item) => Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 16,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 6, color: color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ))
              .toList(),
    );
  }
}
