import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class HomeQuotaCard extends StatelessWidget {
  const HomeQuotaCard({
    super.key,
    required this.usedQuota,
    required this.totalQuota,
    required this.onUpgradeTap,
    this.isPremium = false,
    this.isUnlimited = false,
  });

  final int usedQuota;
  final int totalQuota;
  final VoidCallback onUpgradeTap;
  final bool isPremium;
  final bool isUnlimited;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final progress = isUnlimited
        ? 1.0
        : (totalQuota > 0 ? (usedQuota / totalQuota).clamp(0.0, 1.0) : 0.0);
    final quotaText = isUnlimited
        ? 'Paket Ultra · Diagnosis tanpa batas'
        : isPremium
        ? 'Paket Pro · $usedQuota dari $totalQuota diagnosis tersisa'
        : '$usedQuota dari $totalQuota diagnosis gratis tersisa';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EEE9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFFFFDDB6),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 20,
              color: Color(0xFF664000),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quotaText,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE0F2E4),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.forest,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onUpgradeTap,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: const BorderSide(color: Color(0xFFC7D2C9)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isUnlimited ? 'Kelola' : 'Upgrade',
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.forest,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
