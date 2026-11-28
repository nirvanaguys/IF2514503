import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Badge logo resmi DaunKu (ukuran 40x40) untuk header seluruh tab utama.
class DaunKuLogoBadge extends StatelessWidget {
  const DaunKuLogoBadge({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0ECE3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/images/daunku_logo.png',
            width: size - 4,
            height: size - 4,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.eco, color: AppTheme.forest, size: 26),
          ),
        ),
      ),
    );
  }
}
