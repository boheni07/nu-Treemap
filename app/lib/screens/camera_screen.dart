import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'details_screen.dart';
import 'history_screen.dart';
import '../services/local_storage_service.dart';
import '../config.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;

  const CameraScreen({super.key, required this.camera});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  Position? _currentPosition;
  int _pendingCount = 0;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.high,
    );
    _initializeControllerFuture = _controller.initialize();
    _determinePosition();
    _updatePendingCount();
  }

  void _updatePendingCount() {
    setState(() {
      _pendingCount = LocalStorageService.getPendingCount();
    });
  }

  Future<void> _syncData() async {
    if (_pendingCount == 0 || _isSyncing) return;

    setState(() => _isSyncing = true);
    
    final pendingTrees = LocalStorageService.getAllPendingTrees();
    int successCount = 0;

    for (var tree in pendingTrees) {
      try {
        final String baseUrl = AppConfig.baseUrl;
        var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/v1/trees/'));
        
        request.fields['height'] = tree['dimensions']['height'].toString();
        request.fields['crown_width'] = tree['dimensions']['crown_width'].toString();
        request.fields['clear_length'] = tree['dimensions']['clear_length'].toString();
        request.fields['dbh'] = tree['dimensions']['dbh'].toString();
        request.fields['notes'] = tree['notes'] ?? '';
        
        if (tree['location'] != null) {
          request.fields['latitude'] = tree['location']['lat'].toString();
          request.fields['longitude'] = tree['location']['lng'].toString();
        }

        // 로컬 이미지 파일 읽기 (웹에서는 XFile.path가 blob:url이므로 다르게 처리해야 할 수 있음)
        // 여기서는 단순화하여 처리 (모바일/웹 공통 지원 필요 시 추가 작업 예정)
        if (tree['image_path'] != null) {
          // 웹의 경우 XFile.path를 통해 바이트를 가져오기 어려울 수 있으나, 
          // 현재는 모바일 이미지 경로 기준으로 구현하고 웹은 추후 보완
          if (tree['image_path'].startsWith('blob:')) {
             // Web specific: Blob URL은 재사용 불가할 수 있음 (현재는 Placeholder)
          } else {
            request.files.add(await http.MultipartFile.fromPath('photo', tree['image_path']));
          }
        }

        var response = await request.send();
        if (response.statusCode == 200 || response.statusCode == 201) {
          await LocalStorageService.deleteTreeData(tree['id']);
          successCount++;
        }
      } catch (e) {
        print('Sync error for tree ${tree['id']}: $e');
      }
    }

    setState(() => _isSyncing = false);
    _updatePendingCount();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$successCount개의 데이터를 서버로 전송했습니다.')),
      );
    }
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      return;
    }

    Geolocator.getPositionStream(locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    )).listen((Position position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    try {
      await _initializeControllerFuture;
      final image = await _controller.takePicture();
      if (!mounted) return;
      
      // DetailsScreen으로 이동 후 돌아오면 개수 갱신
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DetailsScreen(
            image: image,
            location: _currentPosition,
          ),
        ),
      );
      _updatePendingCount();
    } catch (e) {
      print(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('수목 조사 (TreeMap)', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.green[800],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
              );
            },
            tooltip: '조사 이력 확인',
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(_isSyncing ? Icons.sync : Icons.cloud_upload),
                onPressed: _pendingCount > 0 ? _syncData : null,
                tooltip: '대기 데이터 서버 전송',
              ),
              if (_pendingCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$_pendingCount',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                Positioned.fill(
                  child: CameraPreview(_controller),
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8)
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on, color: Colors.green, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              _currentPosition != null 
                                ? 'Lat: ${_currentPosition!.latitude.toStringAsFixed(6)}'
                                : 'Getting location...',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        if (_currentPosition != null)
                          Text(
                            ' Lng: ${_currentPosition!.longitude.toStringAsFixed(6)}\n Acc: ${_currentPosition!.accuracy.toStringAsFixed(1)}m',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                      ],
                    )
                  )
                ),
                Positioned(
                  bottom: 100,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8)
                      ),
                      child: const Text(
                        'Align tree in center and take a photo',
                        style: TextStyle(color: Colors.white),
                      )
                    )
                  )
                )
              ]
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _takePicture,
        child: const Icon(Icons.camera_alt),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
