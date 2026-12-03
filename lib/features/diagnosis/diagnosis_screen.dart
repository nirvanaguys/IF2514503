import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../auth/screens/login_screen.dart';
import '../auth/services/auth_service.dart';
import '../notifications/screens/notifications_screen.dart';
import '../subscription/models/subscription_models.dart';
import '../subscription/screens/subscription_plans_screen.dart';
import '../subscription/services/subscription_service.dart';
import 'screens/diagnosis_result_screen.dart';
import 'services/diagnosis_service.dart';
import 'widgets/widgets.dart';

class DiagnosisScreen extends StatefulWidget {
  const DiagnosisScreen({
    super.key,
    this.onOpenProfile,
    this.tabActivationListenable,
  });

  final VoidCallback? onOpenProfile;
  final ValueNotifier<int>? tabActivationListenable;

  @override
  State<DiagnosisScreen> createState() => _DiagnosisScreenState();
}

class _DiagnosisScreenState extends State<DiagnosisScreen> {
  final ImagePicker _picker = ImagePicker();
  final AuthService _authService = AuthService();
  final SubscriptionService _subscriptionService = SubscriptionService();
  final DiagnosisService _diagnosisService = DiagnosisService();

  StreamSubscription<supa.AuthState>? _authSubscription;

  String _selectedCategory = 'Semua';
  File? _selectedImage;
  bool _isPickingImage = false;
  bool _isAnalyzing = false;
  QuotaInfo _quotaInfo = QuotaInfo.freeDefault;

  static const List<String> _categories = [
    'Semua',
    'Tanaman Hias',
    'Tanaman Pekarangan',
    'Belum Tahu',
  ];

  @override
  void initState() {
    super.initState();
    _loadQuota();
    _authSubscription = _authService.authStateChanges.listen((_) {
      _handleAuthChanged();
    });
    widget.tabActivationListenable?.addListener(_onTabActivated);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    widget.tabActivationListenable?.removeListener(_onTabActivated);
    super.dispose();
  }

  void _onTabActivated() {
    if (widget.tabActivationListenable?.value == 1) {
      _loadQuota();
    }
  }

  void _handleAuthChanged() {
    final user = _authService.currentUser;
    if (user == null) {
      // Saat logout: bersihkan preview foto & reset kuota ke default
      if (mounted) {
        setState(() {
          _selectedImage = null;
          _selectedCategory = 'Semua';
          _quotaInfo = QuotaInfo.freeDefault;
          _isAnalyzing = false;
          _isPickingImage = false;
        });
      }
      return;
    }
    _loadQuota();
  }

  Future<void> _loadQuota() async {
    final user = _authService.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _quotaInfo = QuotaInfo.freeDefault);
      }
      return;
    }
    final info = await _subscriptionService.getQuotaInfo(user.id);
    if (mounted) setState(() => _quotaInfo = info);
  }

  Future<void> _promptLoginForDiagnosis() async {
    _showMessage(
      'Silakan masuk ke akun terlebih dahulu untuk melakukan diagnosis tanaman.',
    );
    final loggedIn = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (context) => const LoginScreen()));
    if (loggedIn == true && mounted) {
      await _loadQuota();
    }
  }

  Future<void> _handleAnalyze() async {
    if (_isAnalyzing || _selectedImage == null) return;

    final user = _authService.currentUser;
    if (user == null) {
      await _promptLoginForDiagnosis();
      return;
    }

    setState(() => _isAnalyzing = true);

    try {
      final result = await _diagnosisService.diagnose(
        userId: user.id,
        imageFile: _selectedImage!,
        category: _selectedCategory,
      );

      if (!mounted) return;

      // Refresh kuota
      await _loadQuota();

      if (!mounted) return;

      // Navigasi ke halaman hasil
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => DiagnosisResultScreen(result: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString());
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_authService.currentUser == null) {
      await _promptLoginForDiagnosis();
      return;
    }
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);

    try {
      final XFile? pickedImage = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2000,
      );

      if (!mounted) return;
      if (pickedImage != null) {
        setState(() => _selectedImage = File(pickedImage.path));
        _showMessage('Foto berhasil dipilih. Preview tersedia di bawah.');
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showMessage('Tidak dapat membuka foto: ${error.message ?? error.code}');
    } catch (_) {
      if (!mounted) return;
      _showMessage('Terjadi kesalahan saat memilih foto. Coba lagi.');
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            DiagnosisHeader(
              onNotificationTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const NotificationsScreen(),
                  ),
                );
              },
              onProfileTap: () {
                if (widget.onOpenProfile != null) {
                  widget.onOpenProfile!();
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DiagnosisStepper(
                      currentStep: _selectedImage != null ? 2 : 1,
                    ),
                    const SizedBox(height: 16),
                    if (!_authService.isAuthenticated)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2E4),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF125238)
                                .withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(21),
                              ),
                              child: const Icon(
                                Icons.lock_outline,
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
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF143D2A),
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Login ke akun Anda untuk mengambil foto dan menjalankan diagnosis tanaman.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF5C6B60),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: _promptLoginForDiagnosis,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF125238),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                'Masuk',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      DiagnosisQuotaBanner(
                        remainingQuota: _quotaInfo.remaining,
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
                              .then((_) => _loadQuota());
                        },
                      ),
                    const SizedBox(height: 20),
                    CategoryChipsSelector(
                      categories: _categories,
                      selectedCategory: _selectedCategory,
                      onCategorySelected: (category) {
                        setState(() => _selectedCategory = category);
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_selectedImage != null) ...[
                      ImagePreviewCard(
                        image: _selectedImage!,
                        selectedCategory: _selectedCategory,
                        onRemove: () {
                          setState(() => _selectedImage = null);
                        },
                        onAnalyze: _isAnalyzing ? () {} : _handleAnalyze,
                      ),
                      const SizedBox(height: 16),
                    ],
                    ImagePickerSection(
                      isPickingImage: _isPickingImage,
                      onCameraTap: () => _pickImage(ImageSource.camera),
                      onGalleryTap: () => _pickImage(ImageSource.gallery),
                    ),
                    const SizedBox(height: 16),
                    const PhotographyTipsCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
