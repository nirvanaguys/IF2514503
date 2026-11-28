import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../../core/errors/app_exception.dart';
import '../../auth/models/user_profile.dart';

class AccountPreferences {
  final bool notifyOrderUpdates;
  final bool notifyCareReminders;
  final bool notifyPromo;

  const AccountPreferences({
    this.notifyOrderUpdates = true,
    this.notifyCareReminders = true,
    this.notifyPromo = false,
  });

  factory AccountPreferences.fromJson(Map<String, dynamic> json) {
    return AccountPreferences(
      notifyOrderUpdates: json['notify_order_updates'] as bool? ?? true,
      notifyCareReminders: json['notify_care_reminders'] as bool? ?? true,
      notifyPromo: json['notify_promo'] as bool? ?? false,
    );
  }

  AccountPreferences copyWith({
    bool? notifyOrderUpdates,
    bool? notifyCareReminders,
    bool? notifyPromo,
  }) {
    return AccountPreferences(
      notifyOrderUpdates: notifyOrderUpdates ?? this.notifyOrderUpdates,
      notifyCareReminders: notifyCareReminders ?? this.notifyCareReminders,
      notifyPromo: notifyPromo ?? this.notifyPromo,
    );
  }
}

class ProfileService {
  /// Notifier URL foto profil aktif agar seluruh header lintas tab selalu sinkron.
  static final ValueNotifier<String?> avatarUrlNotifier =
      ValueNotifier<String?>(null);

  final supa.SupabaseClient? _client;

  ProfileService({supa.SupabaseClient? client})
    : _client = client ?? _resolveClient();

  static void setCachedAvatarUrl(String? avatarUrl) {
    final clean = (avatarUrl != null && avatarUrl.trim().isNotEmpty)
        ? avatarUrl.trim()
        : null;
    if (avatarUrlNotifier.value != clean) {
      avatarUrlNotifier.value = clean;
    }
  }

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Mengambil data profil berdasarkan userId.
  Future<UserProfile> getProfile(String userId, {String email = ''}) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final data = await client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();

      final profile = UserProfile.fromJson(data, fallbackEmail: email);
      setCachedAvatarUrl(profile.avatarPath);
      return profile;
    } catch (e) {
      debugPrint('Error getProfile: $e');
      throw const DatabaseException('Gagal memuat profil pengguna.');
    }
  }

  /// Mengunggah foto profil ke Supabase Storage bucket `avatars`.
  Future<String> uploadAvatarBytes({
    required String userId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final path =
          '$userId/${DateTime.now().millisecondsSinceEpoch}_$sanitized';

      await client.storage
          .from('avatars')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const supa.FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );

      return client.storage.from('avatars').getPublicUrl(path);
    } catch (e) {
      debugPrint('Error uploadAvatarBytes: $e');
      throw const DatabaseException(
        'Gagal mengunggah foto profil. Pastikan migrasi bucket avatars sudah dijalankan.',
      );
    }
  }

  /// Memperbarui nama tampilan, nomor telepon, dan foto profil.
  Future<UserProfile> updateProfile({
    required String userId,
    required String displayName,
    String? phone,
    String? avatarPath,
    String email = '',
  }) async {
    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      throw const ValidationException('Nama tampilan tidak boleh kosong.');
    }

    try {
      final payload = <String, dynamic>{
        'id': userId,
        'display_name': cleanName,
        'phone': phone?.trim().isNotEmpty == true ? phone!.trim() : null,
        'avatar_path': ?avatarPath,
        'updated_at': DateTime.now().toIso8601String(),
      };

      final response = await client
          .from('profiles')
          .upsert(payload, onConflict: 'id')
          .select()
          .single();

      // Sinkronkan juga metadata auth agar fallback selalu terbaru
      try {
        await client.auth.updateUser(
          supa.UserAttributes(data: {'display_name': cleanName}),
        );
      } catch (metaErr) {
        debugPrint('Notice update auth display_name metadata: $metaErr');
      }

      final updated = UserProfile.fromJson(response, fallbackEmail: email);
      setCachedAvatarUrl(updated.avatarPath);
      return updated;
    } on supa.PostgrestException catch (e) {
      debugPrint('PostgrestException updateProfile: ${e.code} ${e.message}');
      if (e.code == '42P17') {
        throw const DatabaseException(
          'Kebijakan RLS profil di database perlu diperbaiki. Jalankan migrasi 14_fix_rls_relationships_and_seed.sql.',
        );
      }
      throw DatabaseException('Gagal memperbarui profil: ${e.message}');
    } catch (e) {
      debugPrint('Error updateProfile: $e');
      throw const DatabaseException(
        'Gagal memperbarui profil. Silakan coba lagi.',
      );
    }
  }

  /// Mengambil preferensi pengaturan akun pengguna.
  Future<AccountPreferences> fetchPreferences(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) {
      return const AccountPreferences();
    }

    try {
      final data = await client
          .from('profiles')
          .select('notify_order_updates, notify_care_reminders, notify_promo')
          .eq('id', userId)
          .maybeSingle();

      if (data != null) {
        return AccountPreferences.fromJson(data);
      }
    } catch (e) {
      debugPrint('Notice fetchPreferences: $e');
    }
    return const AccountPreferences();
  }

  /// Menyimpan preferensi pengaturan akun pengguna ke tabel profiles.
  Future<void> updatePreferences(
    String userId,
    AccountPreferences prefs,
  ) async {
    final client = _client;
    if (client == null || userId.isEmpty) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      await client.from('profiles').upsert({
        'id': userId,
        'notify_order_updates': prefs.notifyOrderUpdates,
        'notify_care_reminders': prefs.notifyCareReminders,
        'notify_promo': prefs.notifyPromo,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'id');
    } on supa.PostgrestException catch (e) {
      debugPrint(
        'PostgrestException updatePreferences: ${e.code} ${e.message}',
      );
      if (e.code == '42P17') {
        throw const DatabaseException(
          'Kebijakan RLS profil mengalami rekursi (42P17). Jalankan migrasi 14_fix_rls_relationships_and_seed.sql di SQL Editor Supabase.',
        );
      }
      throw DatabaseException('Gagal menyimpan preferensi: ${e.message}');
    } catch (e) {
      debugPrint('Error updatePreferences: $e');
      throw const DatabaseException(
        'Gagal menyimpan preferensi. Silakan coba lagi.',
      );
    }
  }

  /// Mengubah kata sandi akun melalui Supabase Auth.
  Future<void> changePassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const ValidationException('Kata sandi baru minimal 6 karakter.');
    }
    if (newPassword != confirmPassword) {
      throw const ValidationException('Konfirmasi kata sandi tidak cocok.');
    }

    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      await client.auth.updateUser(supa.UserAttributes(password: newPassword));
    } on supa.AuthException catch (e) {
      throw AuthException(e.message, code: e.statusCode);
    } catch (e) {
      debugPrint('Error changePassword: $e');
      throw const AuthException(
        'Gagal memperbarui kata sandi. Silakan coba lagi.',
      );
    }
  }

  /// UC-020: Menghapus / menonaktifkan akun melalui RPC server-side yang tepercaya,
  /// lalu mengakhiri sesi pengguna.
  Future<void> deleteAccount({
    required String confirmationText,
    String? reason,
  }) async {
    if (confirmationText.trim().toUpperCase() != 'HAPUS') {
      throw const ValidationException(
        'Konfirmasi tidak sesuai. Ketik "HAPUS" dengan benar.',
      );
    }

    final client = _client;
    if (client == null) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      await client.rpc(
        'request_account_deletion',
        params: {
          'p_confirmation': confirmationText.trim(),
          'p_reason': reason?.trim(),
        },
      );

      await client.auth.signOut();
    } catch (e) {
      if (e is AppException) rethrow;
      debugPrint('Error deleteAccount: $e');
      throw const DatabaseException(
        'Gagal memproses penghapusan akun. Pastikan migrasi database F17 sudah dijalankan.',
      );
    }
  }
}
