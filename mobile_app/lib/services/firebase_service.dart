import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Dịch vụ đồng bộ dữ liệu thời gian thực giữa Web (GitHub Pages) và Mobile (Android)
/// Sử dụng chung Google Firebase Firestore Collection: "assessment_records"
class FirebaseService {
  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static const String collectionName = 'assessment_records';
  static const String usersCollection = 'users';

  /// Khởi tạo Firebase SDK (Hỗ trợ Android, Web và graceful fallback)
  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      if (kIsWeb) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: "AIzaSyCVtfCHB27aszRGQvvMf13JAXq4EZL9CX0",
            authDomain: "healthcare-xai.firebaseapp.com",
            projectId: "healthcare-xai",
            storageBucket: "healthcare-xai.firebasestorage.app",
            messagingSenderId: "506715356518",
            appId: "1:506715356518:web:20f72d91be3f66583edca7",
            measurementId: "G-E5PEK4MJMR",
          ),
        );
      } else {
        // Trên Android đọc trực tiếp từ google-services.json
        await Firebase.initializeApp();
      }
      _initialized = true;
      debugPrint("Firebase initialized successfully for HealthCare!");
    } catch (e) {
      debugPrint("Firebase initialize notice: $e (Falling back gracefully to local storage)");
    }
  }

  /// Lưu bản ghi ca khám vào Cloud Firestore
  static Future<bool> saveAssessmentRecord(Map<String, dynamic> record) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return false;

    try {
      final docId = record['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
      await FirebaseFirestore.instance
          .collection(collectionName)
          .doc(docId)
          .set(record, SetOptions(merge: true))
          .timeout(const Duration(seconds: 4));
      debugPrint("Firebase: Đã đồng bộ hồ sơ [$docId] lên Firestore thành công!");
      return true;
    } catch (e) {
      debugPrint("Firebase: Lưu lên Firestore không thành công ($e)");
      return false;
    }
  }

  /// Tải danh sách hồ sơ từ Cloud Firestore
  static Future<List<Map<String, dynamic>>> fetchAssessmentRecords() async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return [];

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection(collectionName)
          .get()
          .timeout(const Duration(seconds: 5));

      final List<Map<String, dynamic>> records = [];
      for (final doc in querySnapshot.docs) {
        final raw = doc.data();
        if (_isValidAssessmentDoc(raw)) {
          records.add(normalizeRecord(raw, doc.id));
        }
      }

      // Sắp xếp hồ sơ mới nhất lên đầu
      records.sort((a, b) => _extractTime(b).compareTo(_extractTime(a)));
      return records;
    } catch (e) {
      debugPrint("Firebase fetch notice: $e");
      return [];
    }
  }

  /// Stream lắng nghe dữ liệu thời gian thực từ Firestore
  static Stream<List<Map<String, dynamic>>> streamAssessmentRecords() {
    if (!_initialized) {
      initialize();
    }

    return FirebaseFirestore.instance
        .collection(collectionName)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .where((doc) => _isValidAssessmentDoc(doc.data()))
              .map((doc) => normalizeRecord(doc.data(), doc.id))
              .toList();
          list.sort((a, b) => _extractTime(b).compareTo(_extractTime(a)));
          return list;
        });
  }

  /// Xóa bản ghi khỏi Firestore
  static Future<bool> deleteAssessmentRecord(String id) async {
    if (!_initialized) await initialize();
    if (!_initialized) return false;
    try {
      await FirebaseFirestore.instance.collection(collectionName).doc(id).delete();
      return true;
    } catch (e) {
      debugPrint("Firebase: Xóa hồ sơ thất bại: $e");
      return false;
    }
  }

  static bool _isValidAssessmentDoc(Map<String, dynamic> raw) {
    final pName = (raw['patient_name'] ?? raw['patientName'] ?? '').toString().trim().toLowerCase();
    if (pName == 'init') return false;
    final type = (raw['assessment_type'] ?? raw['assessmentType'] ?? '').toString();
    if (type == 'symptom_screening') return true;
    final hasRisk = raw['risk_probability'] != null || raw['riskProb'] != null;
    final hasBp = raw['ap_hi'] != null || raw['bp'] != null;
    return hasRisk && hasBp;
  }

  /// Chuẩn hóa record để tương thích 100% giữa Web (camelCase) và Mobile/FastAPI (snake_case)
  static Map<String, dynamic> normalizeRecord(Map<String, dynamic> raw, String docId) {
    final isSymptom = (raw['assessment_type'] ?? raw['assessmentType'] ?? '') == 'symptom_screening';

    if (isSymptom) {
      final dateStr = raw['date'] ?? raw['created_at'] ?? 'Gần đây';
      final sev = raw['symptom_severity'] ?? raw['symptomSeverity'] ?? 0;
      return {
        'id': raw['id'] ?? docId,
        'assessment_type': 'symptom_screening',
        'patient_name': raw['patientName'] ?? raw['patient_name'] ?? 'Bệnh nhân',
        'roleType': raw['roleType'] ?? 'patient',
        'risk_probability': null,
        'risk_level': raw['riskLevel'] ?? raw['risk_level'] ?? (sev == 2 ? 'Cảnh báo cao — Cần đi khám sớm' : sev == 1 ? 'Cảnh báo trung bình — Nên đo huyết áp' : 'Triệu chứng hiện tại thấp'),
        'symptom_severity': (sev is num) ? sev.toInt() : 0,
        'symptom_score': (raw['symptom_score'] ?? raw['symptomScore'] ?? 0) is num
            ? ((raw['symptom_score'] ?? raw['symptomScore'] ?? 0) as num).toInt()
            : 0,
        'symptom_factors': raw['symptom_factors'] ?? raw['symptomFactors'] ?? [],
        'ap_hi': null,
        'ap_lo': null,
        'bp': 'Chưa đo',
        'bmi': raw['bmi']?.toString() ?? '--',
        'age': raw['age'] ?? '--',
        'cholesterol': null,
        'gluc': null,
        'smoke': raw['smoke'] ?? 0,
        'alco': raw['alco'] ?? 0,
        'active': raw['active'] ?? 1,
        'created_at': dateStr,
        'recommendation': raw['recommendation'] ?? raw['advice'] ?? '',
      };
    }

    // Parse huyết áp
    int apHi = 120;
    int apLo = 80;
    if (raw['ap_hi'] != null) {
      apHi = (raw['ap_hi'] as num).toInt();
    } else if (raw['bp'] != null) {
      final parts = raw['bp'].toString().split('/');
      if (parts.isNotEmpty) apHi = int.tryParse(parts[0]) ?? 120;
      if (parts.length > 1) apLo = int.tryParse(parts[1]) ?? 80;
    }
    if (raw['ap_lo'] != null) {
      apLo = (raw['ap_lo'] as num).toInt();
    }

    // Parse xác suất nguy cơ
    double riskProb = 0.0;
    if (raw['risk_probability'] != null) {
      riskProb = (raw['risk_probability'] as num).toDouble();
    } else if (raw['riskProb'] != null) {
      riskProb = (raw['riskProb'] as num).toDouble();
    }

    final dateStr = raw['date'] ?? raw['created_at'] ?? 'Gần đây';

    return {
      'id': raw['id'] ?? docId,
      'assessment_type': 'ai_model',
      'patient_name': raw['patientName'] ?? raw['patient_name'] ?? 'Bệnh nhân',
      'roleType': raw['roleType'] ?? 'patient',
      'risk_probability': riskProb,
      'risk_level': raw['riskLevel'] ?? raw['risk_level'] ?? (riskProb >= 0.65 ? 'Nguy cơ cao' : riskProb >= 0.35 ? 'Nguy cơ trung bình' : 'Nguy cơ thấp (An toàn)'),
      'ap_hi': apHi,
      'ap_lo': apLo,
      'bmi': raw['bmi']?.toString() ?? '22.0',
      'age': raw['age'] ?? 50,
      'cholesterol': raw['cholesterol'] ?? raw['chol'] ?? 1,
      'gluc': raw['gluc'] ?? 1,
      'smoke': raw['smoke'] ?? 0,
      'alco': raw['alco'] ?? 0,
      'active': raw['active'] ?? 1,
      'created_at': dateStr,
      'recommendation': raw['recommendation'] ?? raw['advice'] ?? '',
    };
  }

  static int _extractTime(Map<String, dynamic> r) {
    if (r['id'] is num) return (r['id'] as num).toInt();
    if (r['id'] is String) {
      final parsed = int.tryParse(r['id']);
      if (parsed != null) return parsed;
    }
    return 0;
  }

  // ==========================================
  // ĐỒNG BỘ TÀI KHOẢN NGƯỜI DÙNG (COLLECTION: "users")
  // ==========================================

  /// Lưu hoặc cập nhật tài khoản người dùng lên Cloud Firestore
  static Future<bool> saveUser(Map<String, dynamic> user) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return false;

    try {
      final docId = user['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
      await FirebaseFirestore.instance.collection(usersCollection).doc(docId).set({
        'id': user['id'] ?? docId,
        'full_name': user['full_name'] ?? user['fullName'] ?? 'Người dùng',
        'email': (user['email'] as String? ?? '').trim().toLowerCase(),
        'phone': (user['phone'] as String? ?? '').trim(),
        'role': user['role'] ?? 'patient',
        if (user['password'] != null && (user['password'] as String).isNotEmpty)
          'password': user['password'],
        'created_at': user['created_at'] ?? DateTime.now().toIso8601String(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
      debugPrint("Firebase: Đã đồng bộ tài khoản [$docId] lên Firestore thành công!");
      return true;
    } catch (e) {
      debugPrint("Firebase: Lưu tài khoản lên Firestore lưu ý ($e)");
      return false;
    }
  }

  /// Tìm tài khoản trên Cloud Firestore theo email hoặc số điện thoại
  static Future<Map<String, dynamic>?> findUser(String identifier) async {
    if (!_initialized) {
      await initialize();
    }
    if (!_initialized) return null;

    final cleanId = identifier.trim().toLowerCase();
    final rawPhone = identifier.trim();
    if (cleanId.isEmpty) return null;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(usersCollection)
          .get()
          .timeout(const Duration(seconds: 4));
      for (final doc in snapshot.docs) {
        final d = doc.data();
        final dEmail = (d['email'] as String? ?? '').trim().toLowerCase();
        final dPhone = (d['phone'] as String? ?? '').trim();

        if (dEmail == cleanId ||
            (dPhone.isNotEmpty && dPhone == rawPhone) ||
            (dEmail.isNotEmpty && dEmail.startsWith('$cleanId@'))) {
          return {
            'id': d['id'] ?? doc.id,
            'full_name': d['full_name'] ?? d['fullName'] ?? 'Người dùng',
            'email': dEmail,
            'phone': dPhone,
            'role': d['role'] ?? 'patient',
            'password': d['password'],
            'created_at': d['created_at'],
          };
        }
      }
    } catch (e) {
      debugPrint("Firebase: Tìm tài khoản trên Firestore thất bại ($e)");
    }
    return null;
  }
}
