import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../auth/screens/login_screen.dart';
import '../../auth/services/auth_service.dart';
import '../../diagnosis/screens/diagnosis_history_screen.dart';
import '../../diagnosis/screens/diagnosis_result_screen.dart';
import '../../diagnosis/services/diagnosis_service.dart';
import '../../marketplace/models/product_model.dart';
import '../../marketplace/screens/product_detail_screen.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../notifications/services/notification_service.dart';
import '../../profile/services/profile_service.dart';
import '../../subscription/models/subscription_models.dart';
import '../../subscription/screens/subscription_plans_screen.dart';
import '../../subscription/services/subscription_service.dart';
import '../services/home_service.dart';
import '../widgets/widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onStartDiagnosis,
    this.onOpenMarketplace,
    this.onOpenProfile,
    this.tabActivationListenable,
  });

  final VoidCallback? onStartDiagnosis;
  final VoidCallback? onOpenMarketplace;
  final VoidCallback? onOpenProfile;
  final ValueNotifier<int>? tabActivationListenable;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  final _subscriptionService = SubscriptionService();
  final _diagnosisService = DiagnosisService();
  final _homeService = HomeService();
  final _notificationService = NotificationService();

  StreamSubscription<supa.AuthState>? _authSubscription;

  String _displayName = 'Sahabat DaunKu';
  QuotaInfo _quotaInfo = QuotaInfo.freeDefault;

  WeatherInfo _weather = const WeatherInfo.unavailable();
  bool _isLoadingWeather = true;

  List<ProductModel> _recommendedProducts = [];
  bool _isLoadingProducts = true;
  String? _productsError;

  DiagnosisResult? _latestDiagnosis;
  bool _isLoadingDiagnosis = false;

  DailyCareTipModel? _dailyTip;
  bool _isLoadingTip = true;

  @override
  void initState() {
    super.initState();
    _loadAllHomeData();
    _authSubscription = _authService.authStateChanges.listen((_) {
      _loadUserScopedData();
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
    _loadUserScopedData();
  }

  void _onTabActivated() {
    if (widget.tabActivationListenable?.value == 0) {
      _loadUserScopedData();
    }
  }

  Future<void> _loadAllHomeData() async {
    await Future.wait([
      _loadUserScopedData(),
      _loadRecommendedProducts(),
      _loadDailyTip(),
    ]);
  }

  Future<void> _loadUserScopedData() async {
    final user = _authService.currentUser;
    if (user == null) {
      ProfileService.setCachedAvatarUrl(null);
      await _notificationService.refreshUnreadCount(null);
      if (mounted) {
        setState(() {
          _displayName = 'Sahabat DaunKu';
          _quotaInfo = QuotaInfo.freeDefault;
          _latestDiagnosis = null;
          _isLoadingDiagnosis = false;
        });
      }
      await _loadWeather();
      return;
    }

    if (mounted) {
      setState(() => _isLoadingDiagnosis = true);
    }

    final results = await Future.wait([
      _authService.fetchCurrentProfile(),
      _subscriptionService.getQuotaInfo(user.id),
      _diagnosisService.fetchHistory(user.id),
      _homeService.fetchUserDefaultCity(user.id),
      _notificationService.refreshUnreadCount(user.id),
    ]);

    final profile = results[0] as dynamic;
    final quota = results[1] as QuotaInfo;
    final history = results[2] as List<DiagnosisResult>;
    final defaultCity = results[3] as String?;

    ProfileService.setCachedAvatarUrl(profile?.avatarPath as String?);

    if (mounted) {
      final rawName = (profile?.displayName as String?)?.trim() ?? '';
      final firstName = rawName.isNotEmpty
          ? rawName.split(' ').first
          : 'Sahabat DaunKu';
      setState(() {
        _displayName = firstName;
        _quotaInfo = quota;
        _latestDiagnosis = history.isNotEmpty ? history.first : null;
        _isLoadingDiagnosis = false;
      });
    }

    await _loadWeather(cityName: defaultCity);
  }

  Future<void> _loadWeather({String? cityName}) async {
    if (mounted) {
      setState(() => _isLoadingWeather = true);
    }
    final weather = await _homeService.fetchCurrentWeather(cityName: cityName);
    if (mounted) {
      setState(() {
        _weather = weather;
        _isLoadingWeather = false;
      });
    }
  }

  Future<void> _loadRecommendedProducts() async {
    if (mounted) {
      setState(() {
        _isLoadingProducts = true;
        _productsError = null;
      });
    }

    try {
      final products = await _homeService.fetchRecommendedProducts();
      if (mounted) {
        setState(() {
          _recommendedProducts = products;
          _isLoadingProducts = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _recommendedProducts = [];
          _productsError = 'Gagal memuat produk rekomendasi dari database. Periksa koneksi Anda.';
          _isLoadingProducts = false;
        });
      }
    }
  }

  Future<void> _loadDailyTip() async {
    if (mounted) {
      setState(() => _isLoadingTip = true);
    }
    final tip = await _homeService.fetchDailyCareTip();
    if (mounted) {
      setState(() {
        _dailyTip = tip;
        _isLoadingTip = false;
      });
    }
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
  }

  void _openDiagnosisHistory() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => const DiagnosisHistoryScreen(),
          ),
        )
        .then((_) => _loadUserScopedData());
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = _authService.isAuthenticated;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            HomeHeader(
              onNotificationTap: _openNotifications,
              onProfileTap: widget.onOpenProfile,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadAllHomeData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Sapaan Pengguna Nyata & Cuaca Open-Meteo
                      GreetingWeatherSection(
                        userName: _displayName,
                        temperature: _weather.temperatureText,
                        weatherCondition: _weather.conditionText,
                        isWeatherLoading: _isLoadingWeather,
                        isWeatherAvailable: _weather.isAvailable,
                        weatherCode: _weather.weatherCode,
                      ),
                      const SizedBox(height: 16),

                      // 2. Hero Diagnosis Card
                      HeroDiagnosisCard(
                        onDiagnosisTap: () {
                          widget.onStartDiagnosis?.call();
                        },
                      ),
                      const SizedBox(height: 14),

                      // 3. Kuota Diagnosis Card (hanya tampil saat sudah login; jika tamu, tampilkan ajakan login)
                      if (isLoggedIn)
                        HomeQuotaCard(
                          usedQuota: _quotaInfo.remaining,
                          totalQuota: _quotaInfo.quotaLimit,
                          isPremium: _quotaInfo.isPremium,
                          isUnlimited: _quotaInfo.isUnlimited,
                          onUpgradeTap: () {
                            Navigator.of(context)
                                .push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const SubscriptionPlansScreen(),
                                  ),
                                )
                                .then((_) => _loadUserScopedData());
                          },
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE8EEE9)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE0F2E4),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.lock_outline,
                                  size: 20,
                                  color: Color(0xFF125238),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Masuk untuk Mendiagnosis',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF101F16),
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Login agar bisa menganalisis tanaman dan menyimpan riwayat.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF5C6B60),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed: () {
                                  Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const LoginScreen(),
                                        ),
                                      )
                                      .then((loggedIn) {
                                        if (loggedIn == true) {
                                          _loadUserScopedData();
                                        }
                                      });
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: const BorderSide(
                                    color: Color(0xFF125238),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Masuk',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF125238),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),

                      // 4. Produk Rekomendasi Nyata dari Database
                      RecommendedProductsCarousel(
                        products: _recommendedProducts,
                        isLoading: _isLoadingProducts,
                        errorMessage: _productsError,
                        onRetry: _loadRecommendedProducts,
                        onSeeAllTap: () => widget.onOpenMarketplace?.call(),
                        onProductTap: (product) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  ProductDetailScreen(product: product),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),

                      // 5. Diagnosis Terakhir Nyata & Tombol Lihat Riwayat
                      RecentDiagnosisCard(
                        latestDiagnosis: _latestDiagnosis,
                        isLoggedIn: isLoggedIn,
                        isLoading: _isLoadingDiagnosis,
                        onSeeHistoryTap: _openDiagnosisHistory,
                        onStartDiagnosisTap: () =>
                            widget.onStartDiagnosis?.call(),
                        onTap: () {
                          if (_latestDiagnosis != null) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => DiagnosisResultScreen(
                                  result: _latestDiagnosis!,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // 6. Tip Edukasi Harian Nyata dari Database
                      DailyCareTipCard(
                        isLoading: _isLoadingTip,
                        tipTitle: _dailyTip?.title ?? 'Tips Perawatan Hari Ini',
                        tipText: _dailyTip?.content ?? 'Tips perawatan harian belum tersedia dari server. Tarik layar untuk memuat ulang.',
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
