import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/services/auth_service.dart';
import '../../marketplace/screens/add_review_screen.dart';
import '../../marketplace/services/review_service.dart';
import '../../payment/screens/payment_screen.dart';
import '../../payment/services/payment_service.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';

class OrderDetailScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderModel _order;
  final _orderService = OrderService();
  final _authService = AuthService();
  final _reviewService = ReviewService();
  final _paymentService = PaymentService();
  bool _isCancelling = false;
  bool _isCompleting = false;
  bool _isRequestingRefund = false;
  Set<String> _reviewedProductIds = {};

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    _loadReviewedProducts();
  }

  Future<void> _loadReviewedProducts() async {
    if (_order.status != 'delivered') return;
    final user = _authService.currentUser;
    if (user == null) return;

    final ids = await _reviewService.getReviewedProductIds(
      userId: user.id,
      orderId: _order.id,
    );
    if (mounted) {
      setState(() => _reviewedProductIds = ids);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCancelOrder() async {
    if (_isCancelling) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pesanan?'),
        content: const Text(
          'Pesanan yang sudah dibatalkan tidak dapat dikembalikan. '
          'Stok produk akan dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);

    final user = _authService.currentUser;
    final success = await _orderService.cancelOrder(user?.id ?? '', _order.id);

    if (!mounted) return;

    if (success) {
      setState(() {
        _order = OrderModel(
          id: _order.id,
          buyerId: _order.buyerId,
          status: 'cancelled',
          subtotal: _order.subtotal,
          shippingCost: _order.shippingCost,
          total: _order.total,
          shippingAddressSnapshot: _order.shippingAddressSnapshot,
          paymentProvider: _order.paymentProvider,
          paymentReference: _order.paymentReference,
          createdAt: _order.createdAt,
          items: _order.items,
        );
      });
      _showMessage('Pesanan berhasil dibatalkan.');
    } else {
      _showMessage('Gagal membatalkan pesanan. Silakan coba lagi.');
    }

    setState(() => _isCancelling = false);
  }

  Future<void> _handleCompleteOrder() async {
    if (_isCompleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Pesanan Sudah Diterima?'),
        content: const Text(
          'Pastikan produk telah Anda terima dalam kondisi baik. Status pesanan akan diubah menjadi Selesai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.forest,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Selesaikan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCompleting = true);

    final user = _authService.currentUser;
    final success = await _orderService.completeOrder(
      user?.id ?? '',
      _order.id,
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _order = OrderModel(
          id: _order.id,
          buyerId: _order.buyerId,
          status: 'delivered',
          subtotal: _order.subtotal,
          shippingCost: _order.shippingCost,
          total: _order.total,
          shippingAddressSnapshot: _order.shippingAddressSnapshot,
          paymentProvider: _order.paymentProvider,
          paymentReference: _order.paymentReference,
          createdAt: _order.createdAt,
          items: _order.items,
        );
      });
      _showMessage(
        'Terima kasih! Pesanan selesai. Anda kini dapat memberikan ulasan produk.',
      );
      _loadReviewedProducts();
    } else {
      _showMessage(
        'Gagal menyelesaikan pesanan. Pastikan koneksi lancar dan migrasi terbaru sudah dijalankan.',
      );
    }

    setState(() => _isCompleting = false);
  }

  Future<void> _handleRequestRefund() async {
    if (_isRequestingRefund) return;

    final user = _authService.currentUser;
    if (user == null) {
      _showMessage('Silakan masuk ke akun Anda terlebih dahulu.');
      return;
    }

    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Ajukan Pengembalian Dana'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tuliskan alasan pengajuan pembatalan & refund untuk pesanan ini:',
              style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Contoh: Salah memilih produk atau alamat pengiriman',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.of(ctx).pop(reasonController.text.trim()),
            child: const Text('Kirim Pengajuan'),
          ),
        ],
      ),
    );
    reasonController.dispose();

    if (reason == null || !mounted) return;
    if (reason.length < 5) {
      _showMessage('Alasan pengembalian dana minimal 5 karakter.');
      return;
    }

    setState(() => _isRequestingRefund = true);
    try {
      final result = await _paymentService.requestOrderRefund(
        userId: user.id,
        orderId: _order.id,
        amount: _order.total,
        reason: reason,
      );
      if (!mounted) return;

      final nextStatus = result['status'] ?? 'refund_requested';
      setState(() {
        _order = OrderModel(
          id: _order.id,
          buyerId: _order.buyerId,
          status: nextStatus,
          subtotal: _order.subtotal,
          shippingCost: _order.shippingCost,
          total: _order.total,
          shippingAddressSnapshot: _order.shippingAddressSnapshot,
          paymentProvider: _order.paymentProvider,
          paymentReference: _order.paymentReference,
          createdAt: _order.createdAt,
          items: _order.items,
        );
      });
      _showMessage(result['message'] ?? 'Pengajuan refund berhasil dikirim.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString());
    } finally {
      if (mounted) setState(() => _isRequestingRefund = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final address = _order.shippingAddressSnapshot;
    final recipientName = address['recipient_name'] as String? ?? 'Penerima';
    final phone = address['phone'] as String? ?? '-';
    final line = address['address_line'] as String? ?? '';
    final city = address['city'] as String? ?? '';
    final province = address['province'] as String? ?? '';

    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: const Text(
          'Detail Pesanan',
          style: TextStyle(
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
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8EEE9)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.softGreen,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.receipt_long,
                      color: AppTheme.forest,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ID: ${_order.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _order.statusBadgeText,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.forest,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Alamat Pengiriman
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
                    'Alamat Pengiriman',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$recipientName ($phone)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$line, $city, $province',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF444444),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Daftar Item Pesanan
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
                    'Produk Dipesan',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  ..._order.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppTheme.paleGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.eco,
                              color: AppTheme.forest,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.quantity} x ${item.formattedPrice}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.formattedLineTotal,
                            softWrap: false,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: Color(0xFF101F16),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Rincian Pembayaran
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
                    'Rincian Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Subtotal Produk',
                        style: TextStyle(color: AppTheme.mutedText),
                      ),
                      Text(
                        _order.formattedSubtotal,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Ongkos Kirim',
                        style: TextStyle(color: AppTheme.mutedText),
                      ),
                      Text(
                        _order.formattedShippingCost,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Pembayaran',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        _order.formattedTotal,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: AppTheme.forest,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Info Pengajuan Refund Sedang Ditinjau
            if (_order.status == 'refund_requested') ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF9A6700).withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.hourglass_top, color: Color(0xFF9A6700)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pengajuan pengembalian dana sedang ditinjau. Anda akan menerima notifikasi setelah proses selesai.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF664000),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Tombol Ajukan Refund (khusus status paid / processing sebelum dikirim)
            if (_order.status == 'paid' || _order.status == 'processing') ...[
              OutlinedButton.icon(
                onPressed: _isRequestingRefund ? null : _handleRequestRefund,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC62828),
                  side: const BorderSide(color: Color(0xFFC62828)),
                  minimumSize: const Size(double.infinity, 48),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isRequestingRefund
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFC62828),
                        ),
                      )
                    : const Icon(Icons.currency_exchange_outlined, size: 20),
                label: Text(
                  _isRequestingRefund
                      ? 'Mengirim Pengajuan...'
                      : 'Ajukan Refund / Pembatalan',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Tombol Konfirmasi Pesanan Diterima (khusus status shipped)
            if (_order.status == 'shipped') ...[
              ElevatedButton.icon(
                onPressed: _isCompleting ? null : _handleCompleteOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.forest,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                icon: _isCompleting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline, size: 20),
                label: Text(
                  _isCompleting ? 'Memproses...' : 'Pesanan Diterima (Selesai)',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Tombol Beri Ulasan (hanya untuk delivered)
            if (_order.status == 'delivered') ...[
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
                      'Beri Ulasan Produk',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Bagikan pengalaman Anda untuk membantu pembeli lain.',
                      style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
                    ),
                    const SizedBox(height: 12),
                    ..._order.items.map((item) {
                      final productId = item.productId ?? '';
                      final alreadyReviewed = _reviewedProductIds.contains(
                        productId,
                      );

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.productName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (alreadyReviewed)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.softGreen,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check,
                                      size: 14,
                                      color: AppTheme.forest,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Sudah Diulas',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.forest,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (productId.isNotEmpty)
                              OutlinedButton(
                                onPressed: () {
                                  Navigator.of(context)
                                      .push(
                                        MaterialPageRoute(
                                          builder: (context) => AddReviewScreen(
                                            orderItem: item,
                                            orderId: _order.id,
                                          ),
                                        ),
                                      )
                                      .then((result) {
                                        if (result == true) {
                                          _loadReviewedProducts();
                                        }
                                      });
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.forest,
                                  side: const BorderSide(
                                    color: AppTheme.forest,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text(
                                  'Ulas',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Tombol Lanjutkan Pembayaran & Batalkan Pesanan (hanya untuk pending_payment)
            if (_order.status == 'pending_payment') ...[
              ElevatedButton.icon(
                onPressed: () async {
                  final paid = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (context) => PaymentScreen(
                        orderId: _order.id,
                        paymentMethod: _order.paymentProvider ?? 'bca_va',
                        displayAmount: _order.total,
                        title: 'Pembayaran Pesanan',
                      ),
                    ),
                  );
                  if (paid == true && mounted) {
                    setState(() {
                      _order = OrderModel(
                        id: _order.id,
                        buyerId: _order.buyerId,
                        status: 'paid',
                        subtotal: _order.subtotal,
                        shippingCost: _order.shippingCost,
                        total: _order.total,
                        shippingAddressSnapshot: _order.shippingAddressSnapshot,
                        paymentProvider: _order.paymentProvider,
                        paymentReference: _order.paymentReference,
                        createdAt: _order.createdAt,
                        items: _order.items,
                      );
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.forest,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.payment, size: 20),
                label: const Text(
                  'Bayar / Cek Instruksi Pembayaran',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _isCancelling ? null : _handleCancelOrder,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC62828),
                  side: const BorderSide(color: Color(0xFFC62828)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isCancelling
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFC62828),
                        ),
                      )
                    : const Icon(Icons.cancel_outlined, size: 20),
                label: Text(
                  _isCancelling ? 'Membatalkan...' : 'Batalkan Pesanan',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
