import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../../core/config/ai_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../subscription/services/subscription_service.dart';

/// Model hasil diagnosis.
class DiagnosisResult {
  final String id;
  final String userId;
  final String? imagePath;
  final String? plantName;
  final String resultSummary;
  final double? confidence;
  final String? recommendation;
  final DateTime createdAt;

  const DiagnosisResult({
    required this.id,
    required this.userId,
    this.imagePath,
    this.plantName,
    required this.resultSummary,
    this.confidence,
    this.recommendation,
    required this.createdAt,
  });

  factory DiagnosisResult.fromJson(Map<String, dynamic> json) {
    return DiagnosisResult(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      imagePath: json['image_path'] as String?,
      plantName: json['plant_name'] as String?,
      resultSummary: json['result_summary'] as String? ?? '',
      confidence: (json['confidence'] as num?)?.toDouble(),
      recommendation: json['recommendation'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Service diagnosis tanaman.
///
/// Arsitektur siap menerima AI provider apa pun.
/// Saat ini menggunakan placeholder — hasil diagnosis akan menjelaskan
/// bahwa AI belum terintegrasi.
class DiagnosisService {
  /// Notifier global agar Beranda & Profil langsung sinkron setelah diagnosis baru.
  static final ValueNotifier<int> diagnosisUpdatedNotifier = ValueNotifier<int>(
    0,
  );

  final supa.SupabaseClient? _client;
  final SubscriptionService _subscriptionService = SubscriptionService();
  final String? aiBaseUrl;

  DiagnosisService({supa.SupabaseClient? client, this.aiBaseUrl})
    : _client = client ?? _resolveClient();

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Menjalankan diagnosis pada gambar tanaman.
  ///
  /// Alur:
  /// 1. Cek kuota pengguna
  /// 2. Upload gambar ke storage
  /// 3. Kirim ke AI service (placeholder saat ini)
  /// 4. Simpan hasil ke diagnosis_history
  /// 5. Kurangi kuota
  Future<DiagnosisResult> diagnose({
    required String userId,
    required File imageFile,
    required String category,
  }) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    // 1. Cek ketersediaan kuota sebelum memanggil server AI
    final quota = await _subscriptionService.getQuotaInfo(userId);
    if (!quota.isUnlimited && quota.remaining <= 0) {
      throw const ValidationException(
        'Kuota diagnosis Anda telah habis bulan ini. '
        'Upgrade ke Pro atau Ultra untuk kuota lebih banyak.',
      );
    }

    // 2. Panggil AI service (FastAPI POST /predict)
    final imageBytes = await imageFile.readAsBytes();
    final aiResult = await _callAiService(
      imageBytes: imageBytes,
      fileName: imageFile.uri.pathSegments.isNotEmpty
          ? imageFile.uri.pathSegments.last
          : 'leaf.jpg',
      category: category,
    );

    // 3. Kurangi kuota setelah AI berhasil memproses
    try {
      await _subscriptionService.useQuota(userId);
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ValidationException(
        'Gagal memperbarui kuota diagnosis. Silakan coba lagi.',
      );
    }

    // 4. Upload gambar ke storage
    String? imageUrl;
    try {
      final fileName = '$userId/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await client.storage
          .from('diagnosis')
          .uploadBinary(
            fileName,
            imageBytes,
            fileOptions: const supa.FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );

      imageUrl = client.storage.from('diagnosis').getPublicUrl(fileName);
    } catch (e) {
      debugPrint('Notice upload diagnosis image: $e');
      // Lanjutkan meskipun upload gagal — gambar opsional
    }

    // 5. Simpan hasil ke database
    try {
      final payload = {
        'user_id': userId,
        'image_path': imageUrl,
        'plant_name': aiResult['plant_name'],
        'result_summary': aiResult['result_summary'],
        'confidence': aiResult['confidence'],
        'recommendation': aiResult['recommendation'],
      };

      final response = await client
          .from('diagnosis_history')
          .insert(payload)
          .select()
          .single();

      final result = DiagnosisResult.fromJson(response);
      diagnosisUpdatedNotifier.value++;
      return result;
    } catch (e) {
      debugPrint('Notice save diagnosis: $e');
      diagnosisUpdatedNotifier.value++;
      // Kembalikan hasil meskipun gagal simpan
      return DiagnosisResult(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        imagePath: imageUrl,
        plantName: aiResult['plant_name'] as String?,
        resultSummary: aiResult['result_summary'] as String? ?? '',
        confidence: (aiResult['confidence'] as num?)?.toDouble(),
        recommendation: aiResult['recommendation'] as String?,
        createdAt: DateTime.now(),
      );
    }
  }

  /// Memanggil layanan DaunKu AI (`POST /predict`) dengan multipart upload.
  Future<Map<String, dynamic>> _callAiService({
    Uint8List? imageBytes,
    String fileName = 'leaf.jpg',
    required String category,
  }) async {
    if (imageBytes == null || imageBytes.isEmpty) {
      throw const ValidationException('File gambar kosong atau tidak terbaca.');
    }

    try {
      final predictUri = aiBaseUrl != null
          ? Uri.parse('${AiConfig.cleanBaseUrl(aiBaseUrl!)}/predict')
          : AiConfig.predictUri;
      final request = http.MultipartRequest('POST', predictUri)
        ..files.add(
          http.MultipartFile.fromBytes('file', imageBytes, filename: fileName),
        );

      final streamedResponse = await request.send().timeout(
        AiConfig.requestTimeout,
      );
      final response = await http.Response.fromStream(streamedResponse);

      Map<String, dynamic> body;
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        throw NetworkException(
          'Respons layanan AI tidak valid (HTTP ${response.statusCode}).',
        );
      }

      if (response.statusCode == 413 ||
          response.statusCode == 415 ||
          response.statusCode == 422) {
        final validation = body['validation'] as Map<String, dynamic>?;
        final errMsg =
            validation?['error_message'] as String? ??
            'Gambar tidak valid. Pastikan format JPG/PNG dan ukuran maksimal 10 MB.';
        throw ValidationException(errMsg);
      }

      if (response.statusCode != 200) {
        throw NetworkException(
          'Layanan AI mengembalikan galat (HTTP ${response.statusCode}).',
        );
      }

      return mapApiResponse(body);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const NetworkException(
        'Waktu koneksi ke layanan AI habis. Silakan coba lagi.',
      );
    } on SocketException {
      throw const NetworkException(
        'Layanan AI tidak dapat dijangkau. Pastikan server DaunKu AI sedang berjalan.',
      );
    } catch (e) {
      debugPrint('Notice _callAiService: $e');
      throw const NetworkException(
        'Gagal menghubungi layanan AI. Periksa koneksi Anda lalu coba lagi.',
      );
    }
  }

  /// Memetakan respons JSON `POST /predict` DaunKu AI ke 4 kolom [DiagnosisResult].
  @visibleForTesting
  static Map<String, dynamic> mapApiResponse(Map<String, dynamic> body) {
    final resultState = body['result_state'] as String? ?? 'SPECIES_UNCERTAIN';
    final plant = body['plant'] as Map<String, dynamic>?;
    final condition = body['condition'] as Map<String, dynamic>?;
    final disease = body['disease'] as Map<String, dynamic>?;
    final care = body['care_recommendation'] as Map<String, dynamic>?;
    final disclaimer = body['disclaimer'] as String?;

    final plantIsConfident = plant?['is_confident'] as bool? ?? false;
    final String? plantName = plantIsConfident
        ? (plant?['label'] as String?)
        : null;

    double? confidence;
    if (resultState == 'DISEASE_INDICATION' && disease?['score'] is num) {
      confidence = (disease!['score'] as num).toDouble();
    } else if (resultState == 'HEALTHY' && condition?['score'] is num) {
      confidence = (condition!['score'] as num).toDouble();
    } else if (plant?['score'] is num) {
      confidence = (plant!['score'] as num).toDouble();
    }

    final summaryParts = <String>[];
    final title = care?['title_id'] as String?;
    final message = care?['message_id'] as String?;
    final condLabel = condition?['label'] as String?;
    final symptoms = care?['visual_symptoms'] as String?;
    final warning = care?['similarity_warning'] as String?;

    if (resultState == 'SPECIES_UNCERTAIN') {
      summaryParts.add(
        'Tanaman belum dapat dikenali dengan yakin. Pastikan foto daun cukup dekat, fokus, dan memiliki pencahayaan yang terang, lalu coba foto ulang.',
      );
    } else {
      if (title != null && title.isNotEmpty) {
        summaryParts.add(title);
      }
      if (condLabel != null && condLabel.isNotEmpty) {
        final condId = condLabel == 'Healthy' ? 'Sehat' : 'Kurang Sehat';
        summaryParts.add('Status kondisi daun: $condId.');
      }
      if (message != null && message.isNotEmpty) {
        summaryParts.add(message);
      }
      if (symptoms != null && symptoms.isNotEmpty) {
        summaryParts.add('Gejala visual: $symptoms');
      }
      if (warning != null && warning.isNotEmpty) {
        summaryParts.add('Catatan: $warning');
      }
      if (disclaimer != null && disclaimer.isNotEmpty) {
        summaryParts.add(disclaimer);
      }
    }

    final recParts = <String>[];
    final actions =
        (care?['care_actions'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (actions.isNotEmpty) {
      for (var i = 0; i < actions.length; i++) {
        recParts.add('${i + 1}. ${actions[i]}');
      }
    }
    final escalate = care?['when_to_escalate'] as String?;
    if (escalate != null && escalate.isNotEmpty) {
      recParts.add('\nTindak lanjut: $escalate');
    }
    final sources =
        (care?['source_refs'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (sources.isNotEmpty) {
      recParts.add('\nSumber acuan: ${sources.join(', ')}');
    }

    return {
      'plant_name': plantName,
      'result_summary': summaryParts.join('\n\n'),
      'confidence': confidence,
      'recommendation': recParts.isNotEmpty ? recParts.join('\n') : null,
    };
  }

  /// Mengambil riwayat diagnosis pengguna.
  Future<List<DiagnosisResult>> fetchHistory(String userId) async {
    final client = _client;
    if (client == null) return [];

    try {
      final response = await client
          .from('diagnosis_history')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map((json) => DiagnosisResult.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Notice fetchHistory: $e');
      return [];
    }
  }

  /// Menghitung jumlah diagnosis yang sudah dilakukan pengguna.
  Future<int> countDiagnoses(String userId) async {
    final client = _client;
    if (client == null) return 0;

    try {
      final response = await client
          .from('diagnosis_history')
          .select('id')
          .eq('user_id', userId);
      return (response as List<dynamic>).length;
    } catch (e) {
      debugPrint('Notice countDiagnoses: $e');
      return 0;
    }
  }

  /// Menghapus satu item riwayat diagnosis milik pengguna.
  Future<bool> deleteDiagnosis(String userId, String diagnosisId) async {
    final client = _client;
    if (client == null || userId.isEmpty || diagnosisId.isEmpty) return false;

    try {
      await client
          .from('diagnosis_history')
          .delete()
          .eq('id', diagnosisId)
          .eq('user_id', userId);
      diagnosisUpdatedNotifier.value++;
      return true;
    } catch (e) {
      debugPrint('Notice deleteDiagnosis: $e');
      return false;
    }
  }

  /// Menghapus seluruh riwayat diagnosis milik pengguna.
  Future<bool> clearHistory(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return false;

    try {
      await client.from('diagnosis_history').delete().eq('user_id', userId);
      diagnosisUpdatedNotifier.value++;
      return true;
    } catch (e) {
      debugPrint('Notice clearHistory: $e');
      return false;
    }
  }
}
