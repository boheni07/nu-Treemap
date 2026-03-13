import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb;
import '../config.dart';

class TreeViewScreen extends StatelessWidget {
  final Map<String, dynamic> tree;

  const TreeViewScreen({super.key, required this.tree});

  @override
  Widget build(BuildContext context) {
    final dimensions = tree['dimensions'] ?? {};
    final aiDimensions = tree['ai_dimensions'] ?? {};
    final status = tree['status'] ?? 'pending';
    final photoPath = tree['photo_path'];
    final String baseUrl = AppConfig.baseUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text('수목 #${tree['id']} 상세 정보'),
        backgroundColor: Colors.green[800],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photoPath != null)
              Image.network(
                '$baseUrl/${photoPath.replaceAll('\\', '/')}',
                height: 300,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: Colors.grey[300],
                  child: const Icon(Icons.broken_image, size: 50),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusBadge(status),
                  const SizedBox(height: 20),
                  const Text('현장 조사 데이터', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(),
                  _buildInfoRow('수고', '${dimensions['height']} m'),
                  _buildInfoRow('수관폭', '${dimensions['crown_width']} m'),
                  _buildInfoRow('지하고', '${dimensions['clear_length']} m'),
                  _buildInfoRow('흉고직경', '${dimensions['dbh']} cm'),
                  
                  if (status == 'completed' && aiDimensions.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('AI 자동 분석 결과', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue)),
                    const Divider(color: Colors.blue),
                    _buildInfoRow('AI 수고', '${aiDimensions['height']} m'),
                    _buildInfoRow('AI 흉고직경', '${aiDimensions['dbh']} cm'),
                    _buildInfoRow('오차 (Height)', '${(aiDimensions['height'] - dimensions['height']).toStringAsFixed(2)} m'),
                  ],
                  
                  if (tree['notes'] != null && tree['notes'].toString().isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('특이사항', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const Divider(),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(tree['notes']),
                    ),
                  ],
                  
                  const SizedBox(height: 24),
                  const Text('위치 정보', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(),
                  _buildInfoRow('위도', '${tree['location']?['lat']}'),
                  _buildInfoRow('경도', '${tree['location']?['lng']}'),
                  _buildInfoRow('조사 일시', '${tree['created_at']}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color = Colors.grey;
    if (status == 'completed') color = Colors.green;
    else if (status == 'processing') color = Colors.blue;
    else if (status == 'failed') color = Colors.red;
    else if (status == 'pending') color = Colors.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        'AI STATUS: ${status.toUpperCase()}',
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 16)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }
}
