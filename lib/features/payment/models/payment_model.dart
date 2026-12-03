class PaymentModel {
  final String id;
  final String userId;
  final String? orderId;
  final String? subscriptionId;
  final String provider;
  final String paymentMethod;
  final String externalId;
  final String? providerTransactionId;
  final int amount;
  final String currency;
  final String status; // pending, paid, failed, expired, cancelled, refunded
  final String? paymentUrl;
  final String? vaNumber;
  final String? qrString;
  final DateTime? expiresAt;
  final DateTime? paidAt;
  final DateTime createdAt;

  const PaymentModel({
    required this.id,
    required this.userId,
    this.orderId,
    this.subscriptionId,
    required this.provider,
    required this.paymentMethod,
    required this.externalId,
    this.providerTransactionId,
    required this.amount,
    this.currency = 'IDR',
    required this.status,
    this.paymentUrl,
    this.vaNumber,
    this.qrString,
    this.expiresAt,
    this.paidAt,
    required this.createdAt,
  });

  bool get isPending => status == 'pending';
  bool get isPaid => status == 'paid';
  bool get isQrPayment => paymentMethod == 'qris' || paymentMethod == 'gopay';
  bool get isVaPayment => paymentMethod.endsWith('_va');
  bool get isTerminalFailure =>
      status == 'failed' || status == 'expired' || status == 'cancelled';

  String get statusLabel {
    switch (status) {
      case 'pending':
        return 'Menunggu Pembayaran';
      case 'paid':
        return 'Pembayaran Berhasil';
      case 'failed':
        return 'Pembayaran Gagal';
      case 'expired':
        return 'Pembayaran Kedaluwarsa';
      case 'cancelled':
        return 'Pembayaran Dibatalkan';
      case 'refunded':
        return 'Dana Dikembalikan';
      default:
        return status;
    }
  }

  String get methodLabel {
    switch (paymentMethod) {
      case 'bca_va':
        return 'BCA Virtual Account';
      case 'bni_va':
        return 'BNI Virtual Account';
      case 'bri_va':
        return 'BRI Virtual Account';
      case 'permata_va':
        return 'Permata Virtual Account';
      case 'qris':
        return 'QRIS';
      case 'gopay':
        return 'GoPay';
      case 'snap':
        return 'Kartu / E-Wallet Lainnya';
      default:
        return paymentMethod;
    }
  }

  String get formattedAmount {
    final str = amount.toString();
    final buffer = StringBuffer('Rp ');
    final len = str.length;
    for (int i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      orderId: json['order_id'] as String?,
      subscriptionId: json['subscription_id'] as String?,
      provider: json['provider'] as String? ?? 'midtrans_sandbox',
      paymentMethod: json['payment_method'] as String? ?? 'bca_va',
      externalId: json['external_id'] as String? ?? '',
      providerTransactionId: json['provider_transaction_id'] as String?,
      amount: json['amount'] as int? ?? 0,
      currency: json['currency'] as String? ?? 'IDR',
      status: json['status'] as String? ?? 'pending',
      paymentUrl: json['payment_url'] as String?,
      vaNumber: json['va_number'] as String?,
      qrString: json['qr_string'] as String?,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'] as String)?.toLocal()
          : null,
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'] as String)?.toLocal()
          : null,
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'] as String)?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }
}
