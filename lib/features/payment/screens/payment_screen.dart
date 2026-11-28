import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../models/payment_model.dart';
import '../services/payment_service.dart';

class PaymentScreen extends StatefulWidget {
  final PaymentModel? initialPayment;
  final String? orderId;
  final String? subscriptionPlanId;
  final String paymentMethod;
  final int? displayAmount;
  final String title;

  const PaymentScreen({
    super.key,
    this.initialPayment,
    this.orderId,
    this.subscriptionPlanId,
    this.paymentMethod = 'bca_va',
    this.displayAmount,
    this.title = 'Pembayaran Sandbox',
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _paymentService = PaymentService();

  PaymentModel? _payment;
  bool _isLoading = false;
  bool _isCheckingStatus = false;
  String? _errorMessage;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    if (widget.initialPayment != null) {
      _payment = widget.initialPayment;
    } else {
      _initPayment();
    }
  }

  Future<void> _initPayment() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _errorCode = null;
    });

    try {
      PaymentModel? payment;
      if (widget.orderId != null) {
        // Cek apakah sudah ada payment pending di DB
        final existing = await _paymentService.fetchLatestPaymentForOrder(
          widget.orderId!,
        );
        if (existing != null &&
            existing.isPending &&
            (existing.expiresAt == null ||
                existing.expiresAt!.isAfter(DateTime.now()))) {
          payment = existing;
        } else {
          payment = await _paymentService.createOrderPayment(
            orderId: widget.orderId!,
            paymentMethod: widget.paymentMethod,
          );
        }
      } else if (widget.subscriptionPlanId != null) {
        payment = await _paymentService.createSubscriptionPayment(
          planId: widget.subscriptionPlanId!,
          paymentMethod: widget.paymentMethod,
        );
      }

      if (mounted) {
        setState(() {
          _payment = payment;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _checkStatus() async {
    final payment = _payment;
    if (payment == null || _isCheckingStatus) return;

    setState(() => _isCheckingStatus = true);

    try {
      final updated = await _paymentService.checkPaymentStatus(payment.id);
      if (!mounted) return;
      setState(() => _payment = updated);

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Status terbaru: ${updated.statusLabel}'),
            backgroundColor: updated.isPaid ? AppTheme.forest : null,
          ),
        );
    } catch (e) {
      // Fallback baca dari DB jika webhook sudah memperbarui tabel payments
      final fromDb = await _paymentService.fetchPaymentById(payment.id);
      if (!mounted) return;
      if (fromDb != null) {
        setState(() => _payment = fromDb);
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isCheckingStatus = false);
    }
  }

  void _copyText(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label disalin ke clipboard.')));
  }

  Color _statusBgColor(String status) {
    switch (status) {
      case 'paid':
        return AppTheme.softGreen;
      case 'failed':
      case 'expired':
      case 'cancelled':
        return const Color(0xFFFFDAD6);
      default:
        return const Color(0xFFFFF8E1);
    }
  }

  Color _statusFgColor(String status) {
    switch (status) {
      case 'paid':
        return AppTheme.forest;
      case 'failed':
      case 'expired':
      case 'cancelled':
        return const Color(0xFF93000A);
      default:
        return const Color(0xFF9A6700);
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'paid':
        return Icons.check_circle;
      case 'failed':
      case 'cancelled':
        return Icons.cancel;
      case 'expired':
        return Icons.timer_off;
      default:
        return Icons.hourglass_top;
    }
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[dt.month]} ${dt.year}, '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF101F16),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: AppTheme.forest,
          ),
          onPressed: () => Navigator.of(context).pop(_payment?.isPaid ?? false),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text(
                    'Menghubungi payment gateway sandbox...',
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                  ),
                ],
              ),
            )
          : _errorMessage != null
          ? _buildGatewayConfigError()
          : _payment == null
          ? const Center(child: Text('Data pembayaran tidak tersedia.'))
          : _buildPaymentDetails(_payment!),
    );
  }

  Widget _buildGatewayConfigError() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF9A6700).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 44,
                  color: Color(0xFF9A6700),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Payment Gateway Sandbox Belum Aktif di Server',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF664000),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF664000),
                    height: 1.45,
                  ),
                ),
                if (_errorCode != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Kode: $_errorCode',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.mutedText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EEE9)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Langkah Aktivasi Sandbox (Pemilik Proyek):',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                SizedBox(height: 8),
                Text(
                  '1. Jalankan migrasi SQL 12_payments_and_webhooks.sql di Supabase.\n'
                  '2. Atur secret MIDTRANS_SERVER_KEY (Sandbox) di Supabase Edge Functions.\n'
                  '3. Deploy Edge Functions: create-payment, payment-webhook, dan check-payment-status.\n'
                  '4. Daftarkan URL webhook payment-webhook pada Midtrans Sandbox Dashboard.\n\n'
                  'Status pesanan Anda tetap tersimpan sebagai "Menunggu Pembayaran" sampai pembayaran terverifikasi oleh server.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF333333),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _initPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.forest,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text(
              'Coba Lagi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.forest,
              side: const BorderSide(color: AppTheme.forest),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Kembali'),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentDetails(PaymentModel payment) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Status Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _statusBgColor(payment.status),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  _statusIcon(payment.status),
                  color: _statusFgColor(payment.status),
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payment.statusLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: _statusFgColor(payment.status),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Provider: ${payment.provider}',
                        style: TextStyle(
                          fontSize: 12,
                          color: _statusFgColor(payment.status),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Rincian Nominal & Metode
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EEE9)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Tagihan (Terverifikasi Server)',
                  style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
                ),
                const SizedBox(height: 4),
                Text(
                  payment.formattedAmount,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.forest,
                  ),
                ),
                const Divider(height: 22),
                _infoRow('Metode', payment.methodLabel),
                const SizedBox(height: 8),
                _infoRow('ID Transaksi', payment.externalId),
                if (payment.expiresAt != null && payment.isPending) ...[
                  const SizedBox(height: 8),
                  _infoRow('Batas Bayar', _formatDateTime(payment.expiresAt!)),
                ],
                if (payment.paidAt != null) ...[
                  const SizedBox(height: 8),
                  _infoRow('Dibayar Pada', _formatDateTime(payment.paidAt!)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Instruksi Virtual Account / QRIS / Snap URL
          if (payment.isPending)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8EEE9)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Instruksi Pembayaran Sandbox',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  if (payment.vaNumber != null &&
                      payment.vaNumber!.isNotEmpty) ...[
                    const Text(
                      'Nomor Virtual Account:',
                      style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.paleGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              payment.vaNumber!,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.forest,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Salin VA',
                            icon: const Icon(
                              Icons.copy,
                              size: 20,
                              color: AppTheme.forest,
                            ),
                            onPressed: () =>
                                _copyText('Nomor VA', payment.vaNumber!),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (payment.paymentUrl != null &&
                      payment.paymentUrl!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    if (payment.paymentMethod == 'qris')
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            payment.paymentUrl!,
                            width: 220,
                            height: 220,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.qr_code_2,
                              size: 100,
                              color: AppTheme.forest,
                            ),
                          ),
                        ),
                      )
                    else ...[
                      const Text(
                        'Tautan Pembayaran Sandbox:',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.mutedText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              payment.paymentUrl!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.forest,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.copy,
                              size: 18,
                              color: AppTheme.forest,
                            ),
                            onPressed: () => _copyText(
                              'Tautan pembayaran',
                              payment.paymentUrl!,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Untuk pengujian sandbox Midtrans, gunakan Midtrans Payment Simulator dengan nomor VA / kode QR di atas, lalu tekan "Cek Status Pembayaran" atau tunggu webhook otomatis.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.mutedText,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          if (payment.isPending)
            ElevatedButton.icon(
              onPressed: _isCheckingStatus ? null : _checkStatus,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.forest,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              icon: _isCheckingStatus
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.verified_outlined, size: 20),
              label: Text(
                _isCheckingStatus
                    ? 'Memverifikasi ke Server...'
                    : 'Cek Status Pembayaran',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(payment.isPaid),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.forest,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Selesai',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.mutedText),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF101F16),
            ),
          ),
        ),
      ],
    );
  }
}
