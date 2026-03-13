import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

class AppConfig {
  // TODO: 실제 폰에서 테스트 시 아래 IP 주소를 본인 PC의 IP 주소로 변경하세요.
  // 예: static const String pcIp = '192.168.0.10';
  static const String pcIp = '10.0.2.2'; // 기본 에뮬레이터 주소

  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8001';
    }
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        // 실제 기기나 에뮬레이터에서 접근 가능한 주소
        return 'http://$pcIp:8001';
      }
    } catch (e) {
      // Platform check may fail on some environments
    }
    return 'http://localhost:8001';
  }
}
