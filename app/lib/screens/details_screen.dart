import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import '../services/local_storage_service.dart';
import '../config.dart';

class DetailsScreen extends StatefulWidget {
  final XFile image;
  final Position? location;

  const DetailsScreen({
    super.key,
    required this.image,
    required this.location,
  });

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  
  // Dimensions
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _crownWidthController = TextEditingController();
  final TextEditingController _clearLengthController = TextEditingController();
  final TextEditingController _dbhController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  
  bool _isUploading = false;

  @override
  void dispose() {
    _heightController.dispose();
    _crownWidthController.dispose();
    _clearLengthController.dispose();
    _dbhController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitData() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isUploading = true;
      });
      
      try {
        final String baseUrl = AppConfig.baseUrl;
        
        var request = http.MultipartRequest(
          'POST', 
          Uri.parse('$baseUrl/api/v1/trees/')
        );
        
        // Add text fields
        request.fields['height'] = _heightController.text;
        request.fields['crown_width'] = _crownWidthController.text;
        request.fields['clear_length'] = _clearLengthController.text;
        request.fields['dbh'] = _dbhController.text;
        request.fields['notes'] = _notesController.text;
        
        if (widget.location != null) {
          request.fields['latitude'] = widget.location!.latitude.toString();
          request.fields['longitude'] = widget.location!.longitude.toString();
        }
        
        // Add file
        final Uint8List imageBytes = await widget.image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes(
          'photo', 
          imageBytes,
          filename: widget.image.name.isEmpty ? 'upload.jpg' : widget.image.name,
        ));
        
        var response = await request.send();
        
        if (!mounted) return;
        
        if (response.statusCode == 200 || response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('서버 전송 성공!')),
          );
          Navigator.of(context).pop(); // Go back to camera
        } else {
          _showSaveLocallyDialog();
        }
      } catch (e) {
        if (!mounted) return;
        _showSaveLocallyDialog(errorMessage: e.toString());
      } finally {
        if (mounted) {
          setState(() {
            _isUploading = false;
          });
        }
      }
    }
  }

  Future<void> _saveLocally() async {
    setState(() => _isUploading = true);
    try {
      final Map<String, dynamic> treeData = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'dimensions': {
          'height': double.tryParse(_heightController.text) ?? 0,
          'crown_width': double.tryParse(_crownWidthController.text) ?? 0,
          'clear_length': double.tryParse(_clearLengthController.text) ?? 0,
          'dbh': double.tryParse(_dbhController.text) ?? 0,
        },
        'location': widget.location != null ? {
          'lat': widget.location!.latitude,
          'lng': widget.location!.longitude,
        } : null,
        'notes': _notesController.text,
        'image_path': widget.image.path,
        'timestamp': DateTime.now().toIso8601String(),
      };

      await LocalStorageService.saveTreeData(treeData);
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('로컬 저장소에 저장되었습니다. 연결 시 전송 가능합니다.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('로컬 저장 실패: $e')),
      );
    } finally {
      setState(() => _isUploading = false);
    }
  }

  void _showSaveLocallyDialog({String? errorMessage}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('전송 실패'),
        content: Text(errorMessage != null 
          ? '에러 발생: $errorMessage\n\n데이터를 로컬에 저장하시겠습니까?' 
          : '서버 응답 오류가 발생했습니다. 데이터를 로컬에 저장하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _saveLocally();
            }, 
            child: const Text('로컬 저장')
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tree Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 200,
                child: kIsWeb 
                  ? Image.network(widget.image.path, fit: BoxFit.cover)
                  : Image.file(File(widget.image.path), fit: BoxFit.cover),
              ),
              const SizedBox(height: 16),
              if (widget.location != null)
                Text('Location: ${widget.location!.latitude.toStringAsFixed(5)}, ${widget.location!.longitude.toStringAsFixed(5)}', 
                     style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Text('Manual Measurements (1st Extraction)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              
              TextFormField(
                controller: _heightController,
                decoration: const InputDecoration(labelText: 'Height (m)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
                validator: (value) => value == null || value.isEmpty ? 'Please enter height' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _crownWidthController,
                decoration: const InputDecoration(labelText: 'Crown Width (m)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
                validator: (value) => value == null || value.isEmpty ? 'Please enter crown width' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _clearLengthController,
                decoration: const InputDecoration(labelText: 'Clear Length (m)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
                validator: (value) => value == null || value.isEmpty ? 'Please enter clear length' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _dbhController,
                decoration: const InputDecoration(labelText: 'DBH (cm)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
                validator: (value) => value == null || value.isEmpty ? 'Please enter DBH' : null,
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(labelText: 'Additional Notes', border: OutlineInputBorder()),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              
              ElevatedButton(
                onPressed: _isUploading ? null : _submitData,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                ),
                child: _isUploading 
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('서버로 데이터 전송', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _isUploading ? null : _saveLocally,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: BorderSide(color: Colors.green[700]!),
                ),
                child: const Text('로컬에 임시 저장'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
