import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../../core/errors/app_exception.dart';
import '../models/payment_model.dart';

/// Service klien untuk pembayaran melalui Supabase Edge Functions.
///
/// Prinsip keamanan (F10 / SDD):
/// - Tidak menyimpan secret key payment gateway di klien Flutter.
/// - Tidak pernah mengubah status pembayaran menjadi `paid` langsung dari klien.
/// - Nominal transaksi dihitung dan diverifikasi oleh server/Edge Function.
class PaymentService {
  final supa.SupabaseClient? _client;

  PaymentService({supa.SupabaseClient? client})
    : _client = client ?? _resolveClient();

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Memetakan label metode UI ke kode metode gateway.
  static String resolveGatewayMethod(String uiMethod) {
    final lower = uiMethod.toLowerCase();
    if (lower.contains('qris')) return 'qris';
    if (lower.contains('snap')) return 'snap';
    return 'bca_va';
  }

  /// Membuat transaksi pembayaran pesanan melalui Edge Function `create-payment`.
  Future<PaymentModel> createOrderPayment({
    required String orderId,
    required String paymentMethod,
  }) async {
    return _invokeCreatePayment(
      targetType: 'order',
      targetId: orderId,
      paymentMethod: resolveGatewayMethod(paymentMethod),
    );
  }

  /// Membuat transaksi pembayaran langganan Premium melalui Edge Function `create-payment`.
  Future<PaymentModel> createSubscriptionPayment({
    required String planId,
    String paymentMethod = 'bca_va',
  }) async {
    return _invokeCreatePayment(
      targetType: 'subscription',
      targetId: planId,
      paymentMethod: resolveGatewayMethod(paymentMethod),
    );
  }

  Future<PaymentModel> _invokeCreatePayment({
    required String targetType,
    required String targetId,
    required String paymentMethod,
  }) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final response = await client.functions.invoke(
        'create-payment',
        body: {
          'target_type': targetType,
          'target_id': targetId,
          'payment_method': paymentMethod,
        },
      );

      final data = response.data;
      if (data is Map<String, dynamic> && data['payment'] != null) {
        return PaymentModel.fromJson(data['payment'] as Map<String, dynamic>);
      }

      final errorMsg = data is Map<String, dynamic>
          ? (data['error'] as String? ?? 'Gagal membuat transaksi pembayaran.')
          : 'Gagal membuat transaksi pembayaran.';
      final errorCode = data is Map<String, dynamic>
          ? data['code'] as String?
          : null;
      throw AppException(errorMsg, code: errorCode);
    } on supa.FunctionException catch (e) {
      debugPrint('FunctionException create-payment: ${e.status} ${e.details}');
      final details = e.details;
      if (details is Map && details['error'] != null) {
        throw AppException(
          details['error'].toString(),
          code: details['code']?.toString(),
        );
      }
      if (e.status == 404) {
        throw const AppException(
          'Edge Function "create-payment" belum di-deploy ke Supabase. '
          'Deploy fungsi pada folder supabase/functions/ dan atur secret MIDTRANS_SERVER_KEY.',
          code: 'EDGE_FUNCTION_NOT_DEPLOYED',
        );
      }
      throw const AppException(
        'Layanan pembayaran sandbox belum tersedia di server. '
        'Pastikan Edge Function sudah di-deploy dan MIDTRANS_SERVER_KEY sudah diatur.',
        code: 'PAYMENT_GATEWAY_UNAVAILABLE',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      debugPrint('Notice createPayment: $e');
      throw const NetworkException(
        'Tidak dapat terhubung ke layanan pembayaran. Periksa koneksi internet Anda.',
      );
    }
  }

  /// Memeriksa status pembayaran terbaru langsung ke server/gateway.
  Future<PaymentModel> checkPaymentStatus(String paymentId) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final response = await client.functions.invoke(
        'check-payment-status',
        body: {'payment_id': paymentId},
      );

      final data = response.data;
      if (data is Map<String, dynamic> && data['payment'] != null) {
        return PaymentModel.fromJson(data['payment'] as Map<String, dynamic>);
      }

      throw const DatabaseException(
        'Status pembayaran tidak dapat diverifikasi saat ini.',
      );
    } on supa.FunctionException catch (e) {
      debugPrint('FunctionException check-payment-status: ${e.status}');
      final details = e.details;
      if (details is Map && details['error'] != null) {
        throw AppException(
          details['error'].toString(),
          code: details['code']?.toString(),
        );
      }
      throw const AppException(
        'Verifikasi status ke payment gateway belum tersedia. '
        'Pastikan Edge Function "check-payment-status" telah di-deploy.',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw const NetworkException(
        'Gagal menghubungi server untuk memeriksa status pembayaran.',
      );
    }
  }

  /// Mengambil catatan pembayaran terbaru untuk suatu pesanan dari tabel `payments`.
  Future<PaymentModel?> fetchLatestPaymentForOrder(String orderId) async {
    final client = _client;
    if (client == null || orderId.isEmpty) return null;

    try {
      final response = await client
          .from('payments')
          .select()
          .eq('order_id', orderId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response != null) {
        return PaymentModel.fromJson(response);
      }
    } catch (e) {
      debugPrint('Notice fetchLatestPaymentForOrder: $e');
    }
    return null;
  }

  /// Memantau perubahan status pembayaran secara langsung dari database (terupdate oleh webhook).
  Future<PaymentModel?> fetchPaymentById(String paymentId) async {
    final client = _client;
    if (client == null || paymentId.isEmpty) return null;

    try {
      final response = await client
          .from('payments')
          .select()
          .eq('id', paymentId)
          .maybeSingle();

      if (response != null) {
        return PaymentModel.fromJson(response);
      }
    } catch (e) {
      debugPrint('Notice fetchPaymentById: $e');
    }
    return null;
  }
}
