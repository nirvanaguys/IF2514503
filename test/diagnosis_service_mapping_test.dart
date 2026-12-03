import 'package:daunku_app/core/config/ai_config.dart';
import 'package:daunku_app/features/diagnosis/services/diagnosis_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AiConfig', () {
    test('provides valid default predict URI', () {
      expect(AiConfig.predictUri.path, '/predict');
      expect(AiConfig.healthUri.path, '/health');
      expect(AiConfig.modelInfoUri.path, '/model-info');
    });
  });

  group('DiagnosisService.mapApiResponse', () {
    test('maps DISEASE_INDICATION payload cleanly', () {
      final mapped = DiagnosisService.mapApiResponse({
        'result_state': 'DISEASE_INDICATION',
        'plant': {
          'label': 'Tomato (Solanum lycopersicum)',
          'score': 0.995,
          'is_confident': true,
        },
        'condition': {'label': 'Unhealthy', 'score': 0.98},
        'disease': {'label': 'Early Blight (Alternaria solani)', 'score': 0.94},
        'care_recommendation': {
          'title_id': 'Indikasi Bercak Kering / Early Blight',
          'message_id': 'Ditemukan indikasi bercak daun.',
          'visual_symptoms': 'Bercak cokelat konsentris.',
          'care_actions': ['Pangkas daun bawah.', 'Siram di pangkal akar.'],
          'similarity_warning': 'Mirip bercak bakteri.',
          'when_to_escalate': 'Hubungi penyuluh jika meluas.',
          'source_refs': ['APS-COMPENDIA', 'BALITSA-HORTI'],
        },
        'disclaimer': 'Hasil merupakan estimasi visual.',
      });

      expect(mapped['plant_name'], 'Tomato (Solanum lycopersicum)');
      expect(mapped['confidence'], 0.94);
      expect(mapped['result_summary'], contains('Indikasi Bercak Kering'));
      expect(mapped['result_summary'], contains('estimasi visual'));
      expect(mapped['recommendation'], contains('1. Pangkas daun bawah.'));
      expect(mapped['recommendation'], contains('APS-COMPENDIA'));
    });

    test('maps SPECIES_UNCERTAIN with null plant_name', () {
      final mapped = DiagnosisService.mapApiResponse({
        'result_state': 'SPECIES_UNCERTAIN',
        'plant': {'label': 'Rose (Rosa)', 'score': 0.42, 'is_confident': false},
        'condition': {'label': 'Healthy', 'score': 0.65},
        'care_recommendation': {
          'title_id': 'Jenis Tanaman Belum Dapat Diidentifikasi',
          'message_id': 'Silakan foto ulang.',
          'care_actions': ['Ambil foto lebih dekat.'],
        },
        'disclaimer': 'Disclaimer visual.',
      });

      expect(mapped['plant_name'], isNull);
      expect(mapped['confidence'], 0.42);
      expect(mapped['recommendation'], contains('Ambil foto lebih dekat.'));
    });

    test('maps HEALTHY using condition confidence score', () {
      final mapped = DiagnosisService.mapApiResponse({
        'result_state': 'HEALTHY',
        'plant': {
          'label': 'Tomato (Solanum lycopersicum)',
          'score': 0.99,
          'is_confident': true,
        },
        'condition': {'label': 'Healthy', 'score': 0.96},
        'care_recommendation': {
          'title_id': 'Tanaman Terpantau Sehat',
          'message_id': 'Lanjutkan perawatan rutin.',
          'care_actions': ['Jaga sirkulasi udara.'],
        },
      });

      expect(mapped['plant_name'], 'Tomato (Solanum lycopersicum)');
      expect(mapped['confidence'], 0.96);
      expect(mapped['result_summary'], contains('Status kondisi daun: Sehat.'));
    });
  });
}
