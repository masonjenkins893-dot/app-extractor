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
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Row(
      children: [
        Expanded(child: _buildStatCard('Files', result.totalFiles.toString(), Icons.insert_drive_file, Colors.blue)),
        const SizedBox(width: 8),
        Expanded(child: _buildStatCard('Size', '${result.totalSizeMB.toStringAsFixed(1)}MB', Icons.storage, Colors.green)),
        const SizedBox(width: 8),
        Expanded(child: _buildStatCard('Layouts', result.uiLayouts.length.toString(), Icons.dashboard, Colors.purple)),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 10,
            ),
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
