import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

class CaptureScreen extends StatefulWidget {
  final CameraDescription camera;

  const CaptureScreen({super.key, required this.camera});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  
  XFile? mainImage;
  XFile? addImage;
  Position? currentPosition;

  final TextEditingController heightCtrl = TextEditingController();
  final TextEditingController crownWidthCtrl = TextEditingController();
  final TextEditingController clearLengthCtrl = TextEditingController();
  final TextEditingController dbhCtrl = TextEditingController();
  final TextEditingController notesCtrl = TextEditingController();

  bool isUploading = false;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.high,
    );
    _initializeControllerFuture = _controller.initialize();
    _getLocation();
  }

  Future<void> _getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    
    if (permission == LocationPermission.deniedForever) return;

    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      currentPosition = position;
    });
  }

  Future<void> _takeMainPhoto() async {
    try {
      await _initializeControllerFuture;
      final image = await _controller.takePicture();
      setState(() {
        mainImage = image;
      });
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _takeAddPhoto() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);
    if(image != null) {
       setState(() {
         addImage = image;
       });
    }
  }

  Future<void> _submitData() async {
    if (mainImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('대표 사진을 먼저 촬영해주세요.')),
      );
      return;
    }

    setState(() { isUploading = true; });

    try {
      await ApiService.uploadTreeData(
        mainImagePath: mainImage!.path,
        addImagePath: addImage?.path,
        position: currentPosition,
        height: double.tryParse(heightCtrl.text) ?? 0,
        crownWidth: double.tryParse(crownWidthCtrl.text) ?? 0,
        clearLength: double.tryParse(clearLengthCtrl.text) ?? 0,
        dbh: double.tryParse(dbhCtrl.text) ?? 0,
        notes: notesCtrl.text,
      );
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('서버 전송 완료!')),
      );
      
      // 초기화
      setState(() {
        mainImage = null;
        addImage = null;
        heightCtrl.clear();
        crownWidthCtrl.clear();
        clearLengthCtrl.clear();
        dbhCtrl.clear();
        notesCtrl.clear();
      });

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('전송 실패: \$e')),
      );
    } finally {
      setState(() { isUploading = false; });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    heightCtrl.dispose();
    crownWidthCtrl.dispose();
    clearLengthCtrl.dispose();
    dbhCtrl.dispose();
    notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('가로수 정보 수집')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 카메라 프리뷰 혹은 캡처된 이미지
              Container(
                height: 300,
                decoration: BoxDecoration(color: Colors.black12),
                child: mainImage == null 
                  ? FutureBuilder<void>(
                      future: _initializeControllerFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.done) {
                          return CameraPreview(_controller);
                        } else {
                          return const Center(child: CircularProgressIndicator());
                        }
                      },
                    )
                  : Image.asset(mainImage!.path, fit: BoxFit.cover),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: mainImage == null ? _takeMainPhoto : () => setState(() => mainImage = null),
                    icon: Icon(mainImage == null ? Icons.camera : Icons.refresh),
                    label: Text(mainImage == null ? '대표 사진 촬영' : '다시 촬영'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _takeAddPhoto,
                    icon: const Icon(Icons.add_a_photo),
                    label: Text(addImage == null ? '추가 사진' : '추가 사진 변경'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              if (currentPosition != null)
                Text('GPS: \${currentPosition!.latitude.toStringAsFixed(5)}, \${currentPosition!.longitude.toStringAsFixed(5)}'),
              
              const Divider(),
              const Text('1차 크기 정보 입력', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              
              Row(
                children: [
                  Expanded(child: TextField(controller: heightCtrl, decoration: const InputDecoration(labelText: '수고 (m)'), keyboardType: TextInputType.number)),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: crownWidthCtrl, decoration: const InputDecoration(labelText: '수관폭 (m)'), keyboardType: TextInputType.number)),
                ],
              ),
              Row(
                children: [
                  Expanded(child: TextField(controller: clearLengthCtrl, decoration: const InputDecoration(labelText: '지하고 (m)'), keyboardType: TextInputType.number)),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: dbhCtrl, decoration: const InputDecoration(labelText: '흉고직경 (cm)'), keyboardType: TextInputType.number)),
                ],
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: '추가 정보 및 특이사항'),
                maxLines: 2,
              ),

              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: isUploading ? null : _submitData,
                child: isUploading 
                  ? const CircularProgressIndicator()
                  : const Text('서버로 데이터 전송', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
