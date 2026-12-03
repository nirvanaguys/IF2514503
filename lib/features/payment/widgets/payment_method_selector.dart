import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class PaymentMethodOption {
  final String code;
  final String title;
  final String subtitle;
  final IconData icon;

  const PaymentMethodOption({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

/// Daftar metode pembayaran yang didukung oleh gateway Midtrans DaunKu.
const List<PaymentMethodOption> kSupportedPaymentMethods = [
  PaymentMethodOption(
    code: 'bca_va',
    title: 'BCA Virtual Account',
    subtitle: 'Transfer otomatis via m-Banking / ATM BCA',
    icon: Icons.account_balance,
  ),
  PaymentMethodOption(
    code: 'bni_va',
    title: 'BNI Virtual Account',
    subtitle: 'Transfer otomatis via BNI Mobile / ATM BNI',
    icon: Icons.account_balance,
  ),
  PaymentMethodOption(
    code: 'bri_va',
    title: 'BRI Virtual Account',
    subtitle: 'Transfer otomatis via BRImo / ATM BRI',
    icon: Icons.account_balance,
  ),
  PaymentMethodOption(
    code: 'permata_va',
    title: 'Permata Virtual Account',
    subtitle: 'Transfer otomatis via PermataMobile X / ATM',
    icon: Icons.account_balance_wallet_outlined,
  ),
  PaymentMethodOption(
    code: 'qris',
    title: 'QRIS',
    subtitle: 'Scan QR dari semua e-wallet & m-Banking',
    icon: Icons.qr_code_2,
  ),
  PaymentMethodOption(
    code: 'gopay',
    title: 'GoPay',
    subtitle: 'Bayar langsung lewat aplikasi atau QR GoPay',
    icon: Icons.account_balance_wallet,
  ),
  PaymentMethodOption(
    code: 'snap',
    title: 'Kartu / E-Wallet Lainnya',
    subtitle: 'Kartu kredit/debit, ShopeePay, Indomaret & Alfamart',
    icon: Icons.credit_card,
  ),
];

/// Komponen pilihan metode pembayaran bersama untuk Checkout dan Langganan.
class PaymentMethodSelector extends StatelessWidget {
  const PaymentMethodSelector({
    super.key,
    required this.selectedCode,
    required this.onSelected,
    this.compact = false,
  });

  final String selectedCode;
  final ValueChanged<String> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: kSupportedPaymentMethods.map((option) {
        final isSelected = selectedCode == option.code;
        return Padding(
          padding: EdgeInsets.only(bottom: compact ? 6 : 8),
          child: InkWell(
            onTap: () => onSelected(option.code),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 14,
                vertical: compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.softGreen
                    : AppTheme.pageBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? AppTheme.forest : const Color(0xFFE8EEE9),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    option.icon,
                    color: isSelected ? AppTheme.forest : AppTheme.mutedText,
                    size: compact ? 20 : 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontSize: 13,
                            color: const Color(0xFF101F16),
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 1),
                          Text(
                            option.subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.mutedText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    isSelected ? Icons.check_circle : Icons.circle_outlined,
                    color: isSelected ? AppTheme.forest : AppTheme.mutedText,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
