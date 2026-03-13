import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../services/local_storage_service.dart';
import '../config.dart';
import 'details_screen.dart';
import 'tree_view_screen.dart';
import 'package:camera/camera.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _serverTrees = [];
  List<Map<String, dynamic>> _pendingTrees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    
    // Get local pending trees
    _pendingTrees = LocalStorageService.getAllPendingTrees();
    
    try {
      final String baseUrl = AppConfig.baseUrl;
      final response = await http.get(Uri.parse('$baseUrl/api/v1/trees/'));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _serverTrees = List<Map<String, dynamic>>.from(data['trees']);
          });
        }
      }
    } catch (e) {
      print('Error fetching history: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('조사 이력 (History)'),
        backgroundColor: Colors.green[800],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchData,
          ),
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            children: [
              if (_pendingTrees.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('서버 전송 대기 중', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orange)),
                ),
                ..._pendingTrees.map((tree) => _buildTreeTile(tree, isPending: true)),
                const Divider(),
              ],
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('서버 전송 완료', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
              ),
              if (_serverTrees.isEmpty)
                const Center(child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text('전송된 데이터가 없습니다.'),
                ))
              else
                ..._serverTrees.reversed.map((tree) => _buildTreeTile(tree, isPending: false)),
            ],
          ),
    );
  }

  Widget _buildTreeTile(Map<String, dynamic> tree, {required bool isPending}) {
    final dimensions = tree['dimensions'] ?? {};
    final status = tree['status'] ?? 'pending';
    final id = tree['id'];
    
    Color statusColor = Colors.grey;
    if (isPending) statusColor = Colors.orange;
    else if (status == 'completed') statusColor = Colors.green;
    else if (status == 'processing') statusColor = Colors.blue;
    else if (status == 'failed') statusColor = Colors.red;

    return ListTile(
      leading: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.park, color: Colors.green),
      ),
      title: Text('수목 ID: $id'),
      subtitle: Text('Height: ${dimensions['height']}m | DBH: ${dimensions['dbh']}cm'),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: statusColor),
        ),
        child: Text(
          isPending ? 'PENDING' : status.toUpperCase(),
          style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
        ),
      ),
      onTap: isPending ? null : () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TreeViewScreen(tree: tree),
          ),
        );
      },
    );
  }
}
