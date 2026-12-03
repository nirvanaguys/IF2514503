import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/services/auth_service.dart';
import '../../payment/screens/payment_screen.dart';
import '../../payment/widgets/payment_method_selector.dart';
import '../models/subscription_models.dart';
import '../services/subscription_service.dart';

class SubscriptionPlansScreen extends StatefulWidget {
  const SubscriptionPlansScreen({super.key});

  @override
  State<SubscriptionPlansScreen> createState() =>
      _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState extends State<SubscriptionPlansScreen> {
  final _subscriptionService = SubscriptionService();
  final _authService = AuthService();

  List<SubscriptionPlanModel> _plans = [];
  UserSubscriptionModel? _activeSub;
  QuotaInfo _quotaInfo = QuotaInfo.freeDefault;
  bool _isLoading = false;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    final user = _authService.currentUser;
    final plans = await _subscriptionService.fetchPlans();

    UserSubscriptionModel? activeSub;
    QuotaInfo quotaInfo = QuotaInfo.freeDefault;

    if (user != null) {
      activeSub = await _subscriptionService.fetchActiveSubscription(user.id);
      quotaInfo = await _subscriptionService.getQuotaInfo(user.id);
    }

    if (mounted) {
      setState(() {
        _plans = plans;
        _activeSub = activeSub;
        _quotaInfo = quotaInfo;
        _isLoading = false;
      });
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleSubscribe(SubscriptionPlanModel plan) async {
    final user = _authService.currentUser;
    if (user == null) {
      _showMessage('Silakan masuk ke akun Anda terlebih dahulu.');
      final loggedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
      if (loggedIn == true && mounted) {
        await _loadData();
      }
      return;
    }

    String selectedPaymentMethod = 'bca_va';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCE4DD),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Berlangganan ${plan.displayName}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF101F16),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            plan.formattedPrice,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.forest,
                            ),
                          ),
                          Text(
                            plan.periodLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.mutedText,
                            ),
                          ),
                        ],
                      ),
                      if (plan.description != null &&
                          plan.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          plan.description!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.mutedText,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'Pilih Metode Pembayaran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF101F16),
                        ),
                      ),
                      const SizedBox(height: 10),
                      PaymentMethodSelector(
                        selectedCode: selectedPaymentMethod,
                        compact: true,
                        onSelected: (code) {
                          setSheetState(() => selectedPaymentMethod = code);
                        },
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.forest,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Bayar & Aktifkan Paket',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => PaymentScreen(
          subscriptionPlanId: plan.id,
          paymentMethod: selectedPaymentMethod,
          displayAmount: plan.price,
          title: 'Pembayaran ${plan.displayName}',
        ),
      ),
    );

    if (!mounted) return;
    if (paid == true) {
      _showMessage(
        'Pembayaran berhasil! Paket ${plan.displayName} kini aktif.',
      );
    }
    _loadData();
  }

  Future<void> _handleCancelSubscription() async {
    final activeSub = _activeSub;
    final user = _authService.currentUser;
    if (activeSub == null || user == null || _isCancelling) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Batalkan Langganan?'),
        content: const Text(
          'Langganan paket aktif Anda akan dihentikan dan kuota diagnosis akan kembali ke Paket Gratis (10 diagnosis/bulan). Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    final ok = await _subscriptionService.cancelSubscription(
      userId: user.id,
      subscriptionId: activeSub.id,
    );
    if (!mounted) return;

    setState(() => _isCancelling = false);
    if (ok) {
      _showMessage('Langganan paket berhasil dibatalkan.');
      await _loadData();
    } else {
      _showMessage('Gagal membatalkan langganan. Silakan coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: const Text(
          'Paket Premium DaunKu',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF101F16),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: AppTheme.forest,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status kuota saat ini
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE8EEE9)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: _quotaInfo.isPremium
                                    ? const Color(0xFFFFDDB6)
                                    : AppTheme.softGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _quotaInfo.isPremium
                                    ? Icons.workspace_premium
                                    : Icons.eco,
                                color: _quotaInfo.isPremium
                                    ? const Color(0xFF664000)
                                    : AppTheme.forest,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _quotaInfo.isUnlimited
                                        ? 'Paket Ultra Aktif'
                                        : (_quotaInfo.isPremium
                                              ? 'Paket Pro Aktif'
                                              : 'Paket Gratis'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  if (_activeSub != null)
                                    Text(
                                      '${_activeSub!.planName ?? (_quotaInfo.isUnlimited ? "Ultra Tahunan" : "Pro Bulanan")} — '
                                      '${_activeSub!.daysRemaining} hari tersisa',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.mutedText,
                                      ),
                                    )
                                  else if (_quotaInfo.isUnlimited)
                                    const Text(
                                      'Kuota diagnosis tanpa batas (Ultra)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.mutedText,
                                      ),
                                    )
                                  else
                                    Text(
                                      'Kuota: ${_quotaInfo.remaining}/${_quotaInfo.quotaLimit} diagnosis tersisa',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.mutedText,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (_activeSub != null) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: _isCancelling
                                  ? null
                                  : _handleCancelSubscription,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFC62828),
                                side: const BorderSide(
                                  color: Color(0xFFC62828),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: _isCancelling
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFFC62828),
                                      ),
                                    )
                                  : const Icon(Icons.cancel_outlined, size: 16),
                              label: Text(
                                _isCancelling
                                    ? 'Membatalkan...'
                                    : 'Batalkan Langganan',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (!_quotaInfo.isPremium) ...[
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _quotaInfo.quotaLimit > 0
                                  ? (_quotaInfo.usedCount /
                                            _quotaInfo.quotaLimit)
                                        .clamp(0.0, 1.0)
                                  : 0.0,
                              minHeight: 8,
                              backgroundColor: const Color(0xFFE0F2E4),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppTheme.forest,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Judul paket
                  const Text(
                    'Pilih Paket Premium',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF101F16),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tingkatkan pengalaman DaunKu dengan kuota diagnosis lebih banyak.',
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                  ),
                  const SizedBox(height: 16),

                  // Daftar paket
                  ..._plans.map((plan) => _buildPlanCard(plan)),

                  const SizedBox(height: 20),

                  // Info fitur premium
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE8EEE9)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Keuntungan Premium',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _benefitRow(
                          Icons.auto_awesome,
                          'Kuota diagnosis lebih banyak atau tanpa batas',
                        ),
                        _benefitRow(
                          Icons.history,
                          'Riwayat diagnosis tersimpan lengkap',
                        ),
                        _benefitRow(
                          Icons.support_agent,
                          'Prioritas konsultasi ahli tanaman',
                        ),
                        _benefitRow(
                          Icons.discount,
                          'Diskon spesial di marketplace DaunKu',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPlanCard(SubscriptionPlanModel plan) {
    final isCurrentPlan = _activeSub != null && _activeSub!.planId == plan.id;
    final isPopular = plan.slug == 'yearly';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPopular ? AppTheme.forest : const Color(0xFFE8EEE9),
          width: isPopular ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          if (isPopular)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(
                color: AppTheme.forest,
                borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: const Text(
                'HEMAT PALING BANYAK · ULTRA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          plan.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        if (plan.tierBadge.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: plan.isUnlimited
                                  ? const Color(0xFFFFDDB6)
                                  : AppTheme.softGreen,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              plan.tierBadge,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: plan.isUnlimited
                                    ? const Color(0xFF664000)
                                    : AppTheme.forest,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (isCurrentPlan)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.softGreen,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Aktif',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.forest,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      plan.formattedPrice,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.forest,
                      ),
                    ),
                    Text(
                      plan.periodLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  plan.isUnlimited
                      ? '✓ Diagnosis tanpa batas (Ultra)'
                      : '✓ ${plan.diagnosisQuota} diagnosis per bulan (Pro)',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF333333),
                  ),
                ),
                if (plan.description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    plan.description!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.mutedText,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isCurrentPlan
                        ? null
                        : () => _handleSubscribe(plan),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isCurrentPlan
                          ? AppTheme.mutedText
                          : AppTheme.forest,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      isCurrentPlan ? 'Paket Aktif' : 'Pilih Paket Ini',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _benefitRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.forest),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: Color(0xFF333333)),
            ),
          ),
        ],
      ),
    );
  }
}
