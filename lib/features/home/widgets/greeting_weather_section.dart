import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class GreetingWeatherSection extends StatelessWidget {
  const GreetingWeatherSection({
    super.key,
    required this.userName,
    required this.temperature,
    required this.weatherCondition,
    this.isWeatherLoading = false,
    this.isWeatherAvailable = true,
    this.weatherCode,
  });

  final String userName;
  final String temperature;
  final String weatherCondition;
  final bool isWeatherLoading;
  final bool isWeatherAvailable;
  final int? weatherCode;

  IconData _resolveWeatherIcon() {
    if (!isWeatherAvailable) return Icons.cloud_off_outlined;
    final code = weatherCode;
    if (code == null || code == 0) return Icons.wb_sunny;
    if (code == 1 || code == 2) return Icons.wb_cloudy_outlined;
    if (code == 3 || code == 45 || code == 48) return Icons.cloud_outlined;
    if (code >= 51 && code <= 82) return Icons.grain;
    if (code >= 95) return Icons.thunderstorm_outlined;
    return Icons.wb_sunny;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo, $userName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Bagaimana tanamanmu hari ini?',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: isWeatherLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.forest,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _resolveWeatherIcon(),
                      size: 16,
                      color: AppTheme.forest,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isWeatherAvailable
                          ? '$temperature $weatherCondition'
                          : weatherCondition,
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.forest,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
