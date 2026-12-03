import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../../core/theme/app_theme.dart';
import '../../admin/screens/admin_dashboard_screen.dart';
import '../../admin/services/admin_service.dart';
import '../../auth/models/user_profile.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/services/auth_service.dart';
import '../../diagnosis/screens/diagnosis_history_screen.dart';
import '../../diagnosis/services/diagnosis_service.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../notifications/services/notification_service.dart';
import '../../orders/screens/orders_screen.dart';
import '../../orders/services/order_service.dart';
import '../../seller/screens/register_seller_screen.dart';
import '../../seller/screens/seller_dashboard_screen.dart';
import '../../seller/services/seller_service.dart';
import '../../subscription/models/subscription_models.dart';
import '../../subscription/screens/subscription_plans_screen.dart';
import '../../subscription/services/subscription_service.dart';
import '../data/profile_demo_data.dart';
import '../services/profile_service.dart';
import '../widgets/widgets.dart';
import 'account_settings_screen.dart';
import 'delete_account_screen.dart';
import 'edit_profile_screen.dart';
import 'help_faq_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.tabActivationListenable});

  final ValueNotifier<int>? tabActivationListenable;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _orderService = OrderService();
  final _subscriptionService = SubscriptionService();
  final _adminService = AdminService();
  final _diagnosisService = DiagnosisService();
  final _notificationService = NotificationService();

  UserProfile? _currentProfile;
  bool _isLoading = false;
  int _activeOrderCount = 0;
  QuotaInfo _quotaInfo = QuotaInfo.freeDefault;
  bool _isAdmin = false;
  int _completedDiagnosis = 0;
  StreamSubscription<supa.AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _authSubscription = _authService.authStateChanges.listen((_) {
      _loadProfile();
    });
    DiagnosisService.diagnosisUpdatedNotifier.addListener(_onDiagnosisUpdated);
    widget.tabActivationListenable?.addListener(_onTabActivated);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    DiagnosisService.diagnosisUpdatedNotifier.removeListener(
      _onDiagnosisUpdated,
    );
    widget.tabActivationListenable?.removeListener(_onTabActivated);
    super.dispose();
  }

  void _onDiagnosisUpdated() {
    if (_authService.isAuthenticated) {
      _loadProfile();
    }
  }

  void _onTabActivated() {
    if (widget.tabActivationListenable?.value == 3 &&
        _authService.isAuthenticated) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    final user = _authService.currentUser;
    if (user == null) {
      ProfileService.setCachedAvatarUrl(null);
      await _notificationService.refreshUnreadCount(null);
      if (mounted) {
        setState(() {
          _currentProfile = null;
          _activeOrderCount = 0;
          _quotaInfo = QuotaInfo.freeDefault;
          _isAdmin = false;
          _completedDiagnosis = 0;
          _isLoading = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    final results = await Future.wait([
      _authService.fetchCurrentProfile(),
      _orderService.countActiveOrders(user.id),
      _subscriptionService.getQuotaInfo(user.id),
      _adminService.isCurrentUserAdmin(),
      _diagnosisService.countDiagnoses(user.id),
      _notificationService.refreshUnreadCount(user.id),
    ]);

    final loadedProfile = results[0] as UserProfile?;
    ProfileService.setCachedAvatarUrl(loadedProfile?.avatarPath);

    if (mounted) {
      setState(() {
        _currentProfile = loadedProfile;
        _activeOrderCount = results[1] as int;
        _quotaInfo = results[2] as QuotaInfo;
        _isAdmin = results[3] as bool;
        _completedDiagnosis = results[4] as int;
        _isLoading = false;
      });
    }
  }

  Future<void> _openSellerCenter() async {
    if (!_authService.isAuthenticated) {
      _navigateToLogin(
        reason:
            'Silakan masuk akun terlebih dahulu untuk membuka Pusat Penjual.',
      );
      return;
    }

    final user = _authService.currentUser;
    final sellerService = SellerService();
    final profile = await sellerService.fetchSellerProfile(user?.id ?? '');

    if (!mounted) return;

    if (profile != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => SellerDashboardScreen(sellerProfile: profile),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const RegisterSellerScreen()),
      );
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openEditProfile() {
    if (!_authService.isAuthenticated) {
      _navigateToLogin(
        reason: 'Silakan masuk terlebih dahulu untuk mengubah profil Anda.',
      );
      return;
    }

    final user = _authService.currentUser!;
    final profile =
        _currentProfile ??
        UserProfile(
          id: user.id,
          displayName:
              user.userMetadata?['display_name'] as String? ??
              (user.email?.split('@').first ?? 'Pengguna DaunKu'),
          email: user.email ?? '',
        );

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => EditProfileScreen(
              initialProfile: profile,
              onProfileUpdated: (updated) {
                setState(() {
                  _currentProfile = updated;
                });
              },
            ),
          ),
        )
        .then((_) => _loadProfile());
  }

  void _navigateToLogin({String? reason}) {
    if (reason != null) {
      _showMessage(context, reason);
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => LoginScreen(
          onLoginSuccess: () {
            Navigator.of(context).pop();
            _loadProfile();
          },
        ),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    if (!_authService.isAuthenticated) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda harus masuk kembali untuk melihat riwayat diagnosis dan pesanan Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _authService.signOut();
      if (mounted) {
        _showMessage(context, 'Berhasil keluar dari akun.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = _authService.isAuthenticated;
    final displayName = isLoggedIn
        ? (_currentProfile?.displayName ??
              (_authService.currentUser?.userMetadata?['display_name']
                  as String?) ??
              (_authService.currentUser?.email?.split('@').first ??
                  'Pengguna DaunKu'))
        : 'Pengunjung DaunKu';
    final displayEmail = isLoggedIn
        ? (_currentProfile?.email ?? (_authService.currentUser?.email ?? ''))
        : 'Masuk untuk menyinkronkan profil & riwayat';
    final planBadge = !isLoggedIn
        ? 'Mode Pengunjung'
        : (_quotaInfo.isUnlimited
              ? 'Paket Ultra'
              : (_quotaInfo.isPremium
                    ? 'Paket Pro'
                    : ProfileDemoData.planBadge));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header Top Bar
            ProfileHeader(
              onNotificationTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const NotificationsScreen(),
                  ),
                );
              },
            ),

            // Scrollable Content
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadProfile,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Login Prompt Banner jika belum login
                      if (!isLoggedIn) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.softGreen,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.forest.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_circle,
                                color: AppTheme.forest,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Masuk ke DaunKu',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: Color(0xFF101F16),
                                      ),
                                    ),
                                    Text(
                                      'Simpan diagnosis & kelola belanja tanamanmu.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.forest,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () => _navigateToLogin(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.forest,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Masuk',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // 1. Profile User Card
                      ProfileUserCard(
                        userName: _isLoading ? 'Memuat profil...' : displayName,
                        email: _isLoading ? '...' : displayEmail,
                        planBadge: planBadge,
                        avatarUrl: isLoggedIn
                            ? _currentProfile?.avatarPath
                            : null,
                        isLoggedIn: isLoggedIn,
                        onEditTap: _openEditProfile,
                      ),
                      const SizedBox(height: 12),

                      // 2. Bento Key Stats
                      ProfileStatsBento(
                        completedDiagnosis: _completedDiagnosis,
                        activeOrders: _activeOrderCount,
                        remainingQuota: _quotaInfo.remaining,
                        totalQuota: _quotaInfo.quotaLimit,
                        isLoggedIn: isLoggedIn,
                        isPremium: _quotaInfo.isPremium,
                        isUnlimited: _quotaInfo.isUnlimited,
                        onDiagnosisStatsTap: () {
                          if (!isLoggedIn) {
                            _navigateToLogin(
                              reason:
                                  'Masuk untuk melihat riwayat diagnosis Anda.',
                            );
                            return;
                          }
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const DiagnosisHistoryScreen(),
                                ),
                              )
                              .then((_) => _loadProfile());
                        },
                        onOrdersStatsTap: () {
                          if (!isLoggedIn) {
                            _navigateToLogin(
                              reason: 'Masuk untuk melihat pesanan Anda.',
                            );
                            return;
                          }
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) => const OrdersScreen(),
                                ),
                              )
                              .then((_) => _loadProfile());
                        },
                        onQuotaStatsTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const SubscriptionPlansScreen(),
                                ),
                              )
                              .then((_) => _loadProfile());
                        },
                      ),
                      const SizedBox(height: 12),

                      // 3. Upgrade Premium Banner
                      ProfileUpgradeBanner(
                        onUpgradeTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const SubscriptionPlansScreen(),
                                ),
                              )
                              .then((_) => _loadProfile());
                        },
                      ),
                      const SizedBox(height: 16),

                      // 4. Menu Grup 1: Aktivitas & Riwayat
                      ProfileMenuGroup(
                        groupTitle: 'Aktivitas & Riwayat',
                        items: [
                          ProfileMenuItem(
                            icon: Icons.document_scanner_outlined,
                            title: 'Riwayat Diagnosis',
                            subtitle: 'Lihat riwayat scan tanaman & hasil AI',
                            badgeText: '$_completedDiagnosis Scan',
                            badgeColor: AppTheme.softGreen,
                            badgeTextColor: AppTheme.forest,
                            onTap: () {
                              if (!isLoggedIn) {
                                _navigateToLogin(
                                  reason: 'Masuk untuk melihat riwayat diagnosis Anda.',
                                );
                                return;
                              }
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const DiagnosisHistoryScreen(),
                                    ),
                                  )
                                  .then((_) => _loadProfile());
                            },
                          ),
                          ProfileMenuItem(
                            icon: Icons.receipt_long_outlined,
                            title: 'Pesanan Saya',
                            subtitle: 'Status pengiriman obat & pupuk',
                            badgeText: 'Lihat',
                            badgeColor: const Color(0xFFD5EC9A),
                            badgeTextColor: const Color(0xFF3B4D0C),
                            onTap: () {
                              if (!isLoggedIn) {
                                _navigateToLogin(
                                  reason: 'Masuk untuk melihat pesanan Anda.',
                                );
                                return;
                              }
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const OrdersScreen(),
                                    ),
                                  )
                                  .then((_) => _loadProfile());
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 5. Menu Grup 2: Layanan & Komunitas
                      ProfileMenuGroup(
                        groupTitle: 'Layanan & Komunitas',
                        items: [
                          ProfileMenuItem(
                            icon: Icons.storefront_outlined,
                            title: 'Pusat Penjual / Jadi Penjual',
                            subtitle: 'Jual produk perawatan tanamanmu',
                            onTap: _openSellerCenter,
                          ),
                          ProfileMenuItem(
                            icon: Icons.notifications_active_outlined,
                            title: 'Notifikasi & Pengingat Rawat',
                            subtitle: 'Jadwal siram, pupuk & kabar pesanan',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const NotificationsScreen(
                                        initialTabIndex: 1,
                                      ),
                                ),
                              );
                            },
                          ),
                          if (isLoggedIn && _isAdmin)
                            ProfileMenuItem(
                              icon: Icons.admin_panel_settings_outlined,
                              title: 'Dashboard Admin',
                              subtitle: 'Moderasi laporan & data transaksi',
                              badgeText: 'Admin',
                              badgeColor: const Color(0xFFFFEBEE),
                              badgeTextColor: const Color(0xFFC62828),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AdminDashboardScreen(),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 6. Menu Grup 3: Pusat Akun
                      ProfileMenuGroup(
                        groupTitle: 'Pusat Akun',
                        items: [
                          ProfileMenuItem(
                            icon: Icons.help_outline,
                            title: 'Bantuan & FAQ',
                            iconBackgroundColor: const Color(0xFFEFF3EE),
                            iconColor: const Color(0xFF101F16),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const HelpFaqScreen(),
                                ),
                              );
                            },
                          ),
                          if (isLoggedIn) ...[
                            ProfileMenuItem(
                              icon: Icons.settings_outlined,
                              title: 'Pengaturan Akun',
                              iconBackgroundColor: const Color(0xFFEFF3EE),
                              iconColor: const Color(0xFF101F16),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AccountSettingsScreen(),
                                  ),
                                );
                              },
                            ),
                            ProfileMenuItem(
                              icon: Icons.delete_outline,
                              title: 'Hapus Akun',
                              titleColor: const Color(0xFFC62828),
                              iconColor: const Color(0xFFC62828),
                              iconBackgroundColor: const Color(0xFFFFDAD6),
                              onTap: () {
                                Navigator.of(context)
                                    .push<bool>(
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const DeleteAccountScreen(),
                                      ),
                                    )
                                    .then((deleted) {
                                      if (deleted == true) {
                                        _loadProfile();
                                      }
                                    });
                              },
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 7. Tombol Masuk (saat belum login) atau Keluar dari Akun (saat sudah login)
                      OutlinedButton.icon(
                        onPressed: isLoggedIn
                            ? _confirmSignOut
                            : () => _navigateToLogin(),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: isLoggedIn
                              ? const Color(0xFFC62828)
                              : AppTheme.forest,
                          side: const BorderSide(color: Color(0xFFE8EEE9)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: Icon(
                          isLoggedIn ? Icons.logout : Icons.login,
                          size: 20,
                        ),
                        label: Text(
                          isLoggedIn
                              ? 'Keluar dari Akun'
                              : 'Masuk / Daftar Akun',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 8. Footer Info Versi
                      Column(
                        children: [
                          Text(
                            ProfileDemoData.appVersion,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: AppTheme.mutedText,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ProfileDemoData.appTagline,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: AppTheme.mutedText.withValues(
                                    alpha: 0.7,
                                  ),
                                  fontSize: 10,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
