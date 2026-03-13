import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

class ApiService {
  // 에뮬레이터에서 로컬호스트 접근 시 10.0.2.2 사용 
  // 실제 디바이스 테스트 시 올바른 내부 IP(예: 192.168.x.x)로 변경해야 합니다.
  static const String baseUrl = 'http://10.0.2.2:8000/api/v1/trees/';

  static Future<void> uploadTreeData({
    required String mainImagePath,
    String? addImagePath,
    Position? position,
    required double height,
    required double crownWidth,
    required double clearLength,
    required double dbh,
    String notes = "",
  }) async {
    
    // 기기 정보 수집
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    String deviceModel = "Unknown";
    String osVersion = "Unknown";
    
    if (Platform.isAndroid) {
      AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      deviceModel = androidInfo.model;
      osVersion = androidInfo.version.release;
    } else if (Platform.isIOS) {
      IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      deviceModel = iosInfo.utsname.machine;
      osVersion = iosInfo.systemVersion;
    }

    var request = http.MultipartRequest('POST', Uri.parse(baseUrl));
    
    // 메타데이터 필드 추가
    request.fields['device_model'] = deviceModel;
    request.fields['os_version'] = osVersion;
    request.fields['timestamp'] = DateTime.now().toIso8601String();
    
    // GPS 설정 (추후 피사체 계산 로직 반영 가능)
    request.fields['device_lat'] = position?.latitude.toString() ?? "0.0";
    request.fields['device_long'] = position?.longitude.toString() ?? "0.0";
    request.fields['subject_lat'] = position?.latitude.toString() ?? "0.0"; // 현재는 기기 위치와 동일하게 처리
    request.fields['subject_long'] = position?.longitude.toString() ?? "0.0";

    // 측정값 설정
    request.fields['height'] = height.toString();
    request.fields['crown_width'] = crownWidth.toString();
    request.fields['clear_length'] = clearLength.toString();
    request.fields['dbh'] = dbh.toString();
    request.fields['notes'] = notes;

    // 사진 추가
    request.files.add(await http.MultipartFile.fromPath('rep_photo', mainImagePath));
    if (addImagePath != null && addImagePath.isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath('add_photo', addImagePath));
    }

    // 서버로 전송
    var response = await request.send();
    
    if (response.statusCode != 200) {
      throw Exception('Failed to upload data. Status code: \${response.statusCode}');
    }
  }
}
