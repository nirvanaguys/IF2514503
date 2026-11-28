import 'package:flutter/material.dart';

import '../../features/profile/services/profile_service.dart';
import '../theme/app_theme.dart';

/// Avatar lingkaran lintas header (Beranda, Diagnosis, Marketplace, Profil)
/// yang otomatis menampilkan foto profil pengguna yang sedang masuk.
class UserAvatarBadge extends StatelessWidget {
  const UserAvatarBadge({
    super.key,
    this.radius = 18,
    this.fallbackIcon = Icons.person,
    this.fallbackIconSize = 20,
    this.onTap,
  });

  final double radius;
  final IconData fallbackIcon;
  final double fallbackIconSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = ValueListenableBuilder<String?>(
      valueListenable: ProfileService.avatarUrlNotifier,
      builder: (context, avatarUrl, _) {
        final hasPhoto = avatarUrl != null && avatarUrl.isNotEmpty;
        final diameter = radius * 2;
        return CircleAvatar(
          radius: radius,
          backgroundColor: AppTheme.softGreen,
          child: hasPhoto
              ? ClipOval(
                  child: Image.network(
                    avatarUrl,
                    width: diameter,
                    height: diameter,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(
                      fallbackIcon,
                      color: AppTheme.forest,
                      size: fallbackIconSize,
                    ),
                  ),
                )
              : Icon(
                  fallbackIcon,
                  color: AppTheme.forest,
                  size: fallbackIconSize,
                ),
        );
      },
    );

    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}
