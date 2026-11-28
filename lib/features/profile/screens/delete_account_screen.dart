import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/services/auth_service.dart';
import '../services/profile_service.dart';

/// UC-020: Layar penghapusan akun pengguna dengan konfirmasi berlapis
/// (persetujuan kebijakan retensi + konfirmasi teks "HAPUS" + dialog akhir).
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _confirmationController = TextEditingController();
  final _reasonController = TextEditingController();
  final _authService = AuthService();
  final _profileService = ProfileService();

  bool _agreedToPolicy = false;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void dispose() {
    _confirmationController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _agreedToPolicy &&
      _confirmationController.text.trim().toUpperCase() == 'HAPUS' &&
      !_isProcessing;

  Future<void> _handleDeleteAccount() async {
    if (!_canSubmit) {
      setState(() {
        _errorMessage =
            'Centang persetujuan dan ketik "HAPUS" untuk melanjutkan.';
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Akhir Hapus Akun'),
        content: const Text(
          'Tindakan ini bersifat permanen. Profil dan data pribadi Anda akan dianonimkan, toko/produk Anda dinonaktifkan, dan sesi akan segera diakhiri. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Hapus Akun'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      await _profileService.deleteAccount(
        confirmationText: _confirmationController.text,
        reason: _reasonController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akun Anda telah dihapus/dinonaktifkan dan sesi telah diakhiri.',
          ),
          backgroundColor: AppTheme.forest,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: const Text(
          'Hapus Akun',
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
      body: user == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Anda belum login. Tidak ada akun aktif yang dapat dihapus.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppTheme.mutedText),
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Warning banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFDAD6),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFC62828).withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFC62828),
                          size: 28,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Perhatian Sebelum Menghapus Akun',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: Color(0xFF93000A),
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Penghapusan akun tidak dapat dibatalkan. Mohon pahami dampak berikut sebelum melanjutkan.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF93000A),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Kebijakan Data & Retensi
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE8EEE9)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kebijakan Penghapusan & Retensi Data',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: 10),
                        _PolicyPoint(
                          icon: Icons.delete_sweep_outlined,
                          color: Color(0xFFC62828),
                          text: 'Profil pribadi (nama, telepon, foto), alamat pengiriman, keranjang, wishlist, pengingat perawatan, dan notifikasi akan dihapus/dianonimkan.',
                        ),
                        SizedBox(height: 8),
                        _PolicyPoint(
                          icon: Icons.storefront_outlined,
                          color: Color(0xFF9A6700),
                          text: 'Jika Anda terdaftar sebagai penjual, toko dan seluruh produk aktif akan dinonaktifkan dari katalog.',
                        ),
                        SizedBox(height: 8),
                        _PolicyPoint(
                          icon: Icons.receipt_long_outlined,
                          color: AppTheme.forest,
                          text: 'Catatan transaksi pesanan yang pernah selesai tetap dipertahankan secara terbatas untuk kebutuhan audit dan kepatuhan hukum.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDAD6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFF93000A),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Alasan (Opsional)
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
                          'Alasan Penghapusan (Opsional)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _reasonController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            hintText: 'Beri tahu kami masukan Anda agar DaunKu lebih baik...',
                            filled: true,
                            fillColor: AppTheme.pageBackground,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFDCE4DD),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        CheckboxListTile(
                          value: _agreedToPolicy,
                          contentPadding: EdgeInsets.zero,
                          activeColor: const Color(0xFFC62828),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text(
                            'Saya memahami bahwa tindakan ini permanen dan data transaksi tertentu disimpan demi audit.',
                            style: TextStyle(fontSize: 12.5, height: 1.35),
                          ),
                          onChanged: (val) =>
                              setState(() => _agreedToPolicy = val ?? false),
                        ),
                        const SizedBox(height: 12),

                        const Text(
                          'Ketik HAPUS untuk konfirmasi:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF93000A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _confirmationController,
                          textCapitalization: TextCapitalization.characters,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Ketik HAPUS',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFC62828),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFC62828),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  ElevatedButton(
                    onPressed: _canSubmit ? _handleDeleteAccount : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFC62828),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFE0B4B4),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Hapus Akun Permanen',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PolicyPoint extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _PolicyPoint({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF333333),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
