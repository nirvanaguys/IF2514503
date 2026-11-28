import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../diagnosis/services/diagnosis_service.dart';

class RecentDiagnosisCard extends StatelessWidget {
  const RecentDiagnosisCard({
    super.key,
    required this.latestDiagnosis,
    required this.isLoggedIn,
    required this.onSeeHistoryTap,
    required this.onTap,
    required this.onStartDiagnosisTap,
    this.isLoading = false,
  });

  final DiagnosisResult? latestDiagnosis;
  final bool isLoggedIn;
  final VoidCallback onSeeHistoryTap;
  final VoidCallback onTap;
  final VoidCallback onStartDiagnosisTap;
  final bool isLoading;

  String _formatDate(DateTime dt) {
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
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Diagnosis Terakhir',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            InkWell(
              onTap: onSeeHistoryTap,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  children: [
                    Text(
                      'Lihat Riwayat',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppTheme.forest,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppTheme.forest,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isLoading)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EEE9)),
            ),
            child: const Center(child: CircularProgressIndicator()),
          )
        else if (latestDiagnosis == null)
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onStartDiagnosisTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE8EEE9)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppTheme.softGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.document_scanner_outlined,
                        color: AppTheme.forest,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isLoggedIn
                                ? 'Belum Ada Riwayat Diagnosis'
                                : 'Masuk untuk Melihat Riwayat',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isLoggedIn
                                ? 'Ambil foto daun tanamanmu untuk memulai diagnosis pertama.'
                                : 'Riwayat diagnosis tersimpan pada akun DaunKu Anda.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.mutedText,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppTheme.mutedText,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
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
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 64,
                        height: 64,
                        color: AppTheme.softGreen,
                        child:
                            latestDiagnosis!.imagePath != null &&
                                latestDiagnosis!.imagePath!.isNotEmpty
                            ? Image.network(
                                latestDiagnosis!.imagePath!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.eco,
                                    color: AppTheme.forest,
                                    size: 28,
                                  ),
                                ),
                              )
                            : const Center(
                                child: Icon(
                                  Icons.eco,
                                  color: AppTheme.forest,
                                  size: 28,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            latestDiagnosis!.plantName ??
                                'Diagnosis Tanaman Tersimpan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDate(latestDiagnosis!.createdAt),
                            style: textTheme.labelSmall?.copyWith(
                              color: AppTheme.mutedText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: latestDiagnosis!.confidence != null
                                  ? AppTheme.softGreen
                                  : const Color(0xFFFFF3E0),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  latestDiagnosis!.confidence != null
                                      ? Icons.check_circle_outline
                                      : Icons.info_outline,
                                  size: 14,
                                  color: latestDiagnosis!.confidence != null
                                      ? AppTheme.forest
                                      : const Color(0xFF9A6700),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    latestDiagnosis!.confidence != null
                                        ? 'Keyakinan ${(latestDiagnosis!.confidence! * 100).toStringAsFixed(0)}%'
                                        : 'Tersimpan • Menunggu AI',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: latestDiagnosis!.confidence != null
                                          ? AppTheme.forest
                                          : const Color(0xFF9A6700),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppTheme.mutedText,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
