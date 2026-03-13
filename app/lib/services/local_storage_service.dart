import 'package:hive_flutter/hive_flutter.dart';

class LocalStorageService {
  static const String boxName = 'pending_trees';

  // 로컬에 조사 데이터 저장 (오프라인용)
  static Future<void> saveTreeData(Map<String, dynamic> data) async {
    var box = Hive.box(boxName);
    // ID가 없으면 timestamp를 키로 사용
    String id = data['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    await box.put(id, data);
  }

  // 저장된 모든 대기 중인 데이터 가져오기
  static List<Map<String, dynamic>> getAllPendingTrees() {
    var box = Hive.box(boxName);
    return box.values.map((v) => Map<String, dynamic>.from(v)).toList();
  }

  // 성공적으로 전송된 데이터 삭제
  static Future<void> deleteTreeData(String id) async {
    var box = Hive.box(boxName);
    await box.delete(id);
  }

  // 대기 중인 데이터 개수 확인
  static int getPendingCount() {
    return Hive.box(boxName).length;
  }
}
