import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../notifications/services/notification_service.dart';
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
    this.title = 'Pembayaran',
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  final _paymentService = PaymentService();

  PaymentModel? _payment;
  Timer? _pollTimer;
  bool _isLoading = false;
  bool _isCheckingStatus = false;
  String? _errorMessage;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialPayment != null) {
      _payment = widget.initialPayment;
      _startAutoPollingIfPending();
    } else {
      _initPayment();
    }
  }

  @override
  void dispose() {
    _stopAutoPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _payment != null &&
        _payment!.isPending) {
      _checkStatus(silent: true);
    }
  }

  void _startAutoPollingIfPending() {
    _stopAutoPolling();
    if (_payment == null || !_payment!.isPending) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _payment == null || !_payment!.isPending) {
        _stopAutoPolling();
        return;
      }
      _checkStatus(silent: true);
    });
  }

  void _stopAutoPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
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
        _startAutoPollingIfPending();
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

  Future<void> _checkStatus({bool silent = false}) async {
    final payment = _payment;
    if (payment == null || _isCheckingStatus) return;

    if (!silent) {
      setState(() => _isCheckingStatus = true);
    } else {
      _isCheckingStatus = true;
    }

    try {
      final updated = await _paymentService.checkPaymentStatus(payment.id);
      if (!mounted) return;
      setState(() => _payment = updated);

      if (!updated.isPending) {
        _stopAutoPolling();
      }
      if (updated.isPaid) {
        await _recordPaymentSuccessNotification(updated);
      }
    } catch (e) {
      // Fallback baca dari DB jika webhook sudah memperbarui tabel payments
      final fromDb = await _paymentService.fetchPaymentById(payment.id);
      if (!mounted) return;
      if (fromDb != null) {
        setState(() => _payment = fromDb);
        if (!fromDb.isPending) {
          _stopAutoPolling();
        }
        if (fromDb.isPaid) {
          await _recordPaymentSuccessNotification(fromDb);
        }
      }
      if (!mounted || silent) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        if (!silent) {
          setState(() => _isCheckingStatus = false);
        } else {
          _isCheckingStatus = false;
        }
      }
    }
  }

  Future<void> _recordPaymentSuccessNotification(PaymentModel updated) async {
    final isSubscription = updated.subscriptionId != null;
    final refId = updated.orderId ?? updated.subscriptionId ?? updated.id;
    await NotificationService().ensurePaymentSuccessNotification(
      userId: updated.userId,
      type: isSubscription ? 'subscription' : 'order',
      title: isSubscription ? 'Langganan Aktif' : 'Pembayaran Berhasil',
      body: isSubscription
          ? 'Pembayaran langganan Anda berhasil diverifikasi. Paket kini aktif.'
          : 'Pembayaran pesanan Anda berhasil diverifikasi dan siap diproses.',
      referenceId: refId,
    );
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
                    'Menyiapkan detail pembayaran...',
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
      bottomNavigationBar:
          (!_isLoading && _errorMessage == null && _payment != null)
          ? _buildBottomActionBar(_payment!)
          : null,
    );
  }

  Widget _buildBottomActionBar(PaymentModel payment) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: payment.isPending
              ? ElevatedButton.icon(
                  onPressed: _isCheckingStatus ? null : _checkStatus,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forest,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppTheme.forest.withValues(
                      alpha: 0.72,
                    ),
                    disabledForegroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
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
                        ? 'Memeriksa Status...'
                        : 'Cek Status Pembayaran',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(payment.isPaid),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forest,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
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
        ),
      ),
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
                  'Layanan Pembayaran Sedang Tidak Tersedia',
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
                  'Informasi Pesanan',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                SizedBox(height: 8),
                Text(
                  'Pesanan Anda tetap tersimpan dengan status "Menunggu Pembayaran". '
                  'Silakan coba muat ulang beberapa saat lagi atau lanjutkan pembayaran '
                  'melalui halaman Pesanan Saya.',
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
                        payment.methodLabel,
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
                  'Total Tagihan',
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

          // Instruksi Virtual Account / QRIS / Tautan Pembayaran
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
                    'Instruksi Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  if (payment.vaNumber != null &&
                      payment.vaNumber!.isNotEmpty) ...[
                    const Text(
                      'Nomor Virtual Account:',
                      style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.paleGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                payment.vaNumber!,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.forest,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Salin VA',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(6),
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
                    if (payment.isQrPayment)
                      Column(
                        children: [
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE8EEE9),
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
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
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () =>
                                _copyText('Tautan QR', payment.paymentUrl!),
                            icon: const Icon(
                              Icons.copy,
                              size: 16,
                              color: AppTheme.forest,
                            ),
                            label: const Text(
                              'Salin Tautan QR',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.forest,
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      const Text(
                        'Tautan Pembayaran:',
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
                  Text(
                    payment.paymentMethod == 'qris'
                        ? 'Pindai kode QR di atas menggunakan aplikasi e-wallet atau mobile banking yang mendukung QRIS, lalu tekan "Cek Status Pembayaran".'
                        : payment.paymentMethod == 'gopay'
                        ? 'Pindai kode QR di atas menggunakan aplikasi Gojek/GoPay, lalu tekan "Cek Status Pembayaran".'
                        : payment.isVaPayment
                        ? 'Lakukan transfer melalui m-Banking, ATM, atau Internet Banking ke nomor ${payment.methodLabel} di atas sebelum batas waktu berakhir, lalu tekan "Cek Status Pembayaran".'
                        : 'Selesaikan pembayaran melalui tautan di atas sebelum batas waktu berakhir, lalu tekan "Cek Status Pembayaran".',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.mutedText,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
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
