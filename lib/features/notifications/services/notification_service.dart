import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../../core/errors/app_exception.dart';
import '../models/notification_models.dart';
import 'local_notification_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService({supa.SupabaseClient? client}) {
    if (client != null) {
      _instance._client = client;
    }
    return _instance;
  }

  NotificationService._internal() {
    _client = _resolveClient();
  }

  supa.SupabaseClient? _client;

  /// Jumlah notifikasi belum dibaca untuk ikon lonceng di seluruh header.
  final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  // ─── PENGINGAT PERAWATAN (CARE REMINDERS) ───────────────────────────

  Future<List<CareReminderModel>> fetchReminders(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final response = await client
          .from('care_reminders')
          .select()
          .eq('user_id', userId)
          .order('is_completed', ascending: true)
          .order('scheduled_at', ascending: true);

      return (response as List<dynamic>)
          .map(
            (json) => CareReminderModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      debugPrint('Notice fetchReminders: $e');
      throw const DatabaseException(
        'Gagal memuat pengingat perawatan. Pastikan migrasi database F16 sudah dijalankan.',
      );
    }
  }

  Future<CareReminderModel> createReminder({
    required String userId,
    required String plantName,
    required String activityType,
    required String title,
    String? notes,
    required DateTime scheduledAt,
    String repeatRule = 'none',
    bool isActive = true,
  }) async {
    if (plantName.trim().isEmpty) {
      throw const ValidationException('Nama tanaman wajib diisi.');
    }
    if (title.trim().isEmpty) {
      throw const ValidationException('Judul pengingat wajib diisi.');
    }

    final client = _client;
    if (client == null || userId.isEmpty) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final payload = {
        'user_id': userId,
        'plant_name': plantName.trim(),
        'activity_type': activityType,
        'title': title.trim(),
        'notes': notes?.trim().isNotEmpty == true ? notes!.trim() : null,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'repeat_rule': repeatRule,
        'is_active': isActive,
        'is_completed': false,
      };

      final response = await client
          .from('care_reminders')
          .insert(payload)
          .select()
          .single();

      final created = CareReminderModel.fromJson(response);
      await LocalNotificationService().scheduleReminder(created);
      return created;
    } catch (e) {
      debugPrint('Notice createReminder: $e');
      throw const DatabaseException(
        'Gagal menyimpan pengingat perawatan. Silakan coba lagi.',
      );
    }
  }

  Future<CareReminderModel> updateReminder(CareReminderModel reminder) async {
    if (reminder.plantName.trim().isEmpty) {
      throw const ValidationException('Nama tanaman wajib diisi.');
    }
    if (reminder.title.trim().isEmpty) {
      throw const ValidationException('Judul pengingat wajib diisi.');
    }

    final client = _client;
    if (client == null || reminder.userId.isEmpty) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final response = await client
          .from('care_reminders')
          .update(reminder.toInsertJson())
          .eq('id', reminder.id)
          .eq('user_id', reminder.userId)
          .select()
          .single();

      final updated = CareReminderModel.fromJson(response);
      await LocalNotificationService().scheduleReminder(updated);
      return updated;
    } catch (e) {
      debugPrint('Notice updateReminder: $e');
      throw const DatabaseException(
        'Gagal memperbarui pengingat perawatan. Silakan coba lagi.',
      );
    }
  }

  Future<CareReminderModel> toggleReminderActive(
    CareReminderModel reminder,
    bool isActive,
  ) async {
    return updateReminder(reminder.copyWith(isActive: isActive));
  }

  /// Menandai pengingat selesai. Jika berulang, jadwal maju ke siklus berikutnya.
  Future<CareReminderModel> toggleReminderCompleted(
    CareReminderModel reminder,
    bool completed,
  ) async {
    if (completed && reminder.repeatRule != 'none') {
      final nextSchedule = _computeNextSchedule(
        reminder.scheduledAt,
        reminder.repeatRule,
      );
      return updateReminder(
        reminder.copyWith(
          scheduledAt: nextSchedule,
          isCompleted: false,
          completedAt: DateTime.now(),
        ),
      );
    }

    return updateReminder(
      reminder.copyWith(
        isCompleted: completed,
        completedAt: completed ? DateTime.now() : null,
      ),
    );
  }

  Future<void> deleteReminder(String userId, String reminderId) async {
    final client = _client;
    if (client == null || userId.isEmpty) {
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      await client
          .from('care_reminders')
          .delete()
          .eq('id', reminderId)
          .eq('user_id', userId);
      await LocalNotificationService().cancelReminder(reminderId);
    } catch (e) {
      debugPrint('Notice deleteReminder: $e');
      throw const DatabaseException(
        'Gagal menghapus pengingat perawatan. Silakan coba lagi.',
      );
    }
  }

  DateTime _computeNextSchedule(DateTime current, String repeatRule) {
    switch (repeatRule) {
      case 'daily':
        return current.add(const Duration(days: 1));
      case 'every_2_days':
        return current.add(const Duration(days: 2));
      case 'weekly':
        return current.add(const Duration(days: 7));
      case 'biweekly':
        return current.add(const Duration(days: 14));
      case 'monthly':
        return DateTime(
          current.year,
          current.month + 1,
          current.day,
          current.hour,
          current.minute,
        );
      default:
        return current;
    }
  }

  // ─── RIWAYAT NOTIFIKASI IN-APP ──────────────────────────────────────

  Future<List<NotificationItemModel>> fetchNotifications(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) {
      unreadCountNotifier.value = 0;
      throw const NetworkException('Supabase belum terhubung.');
    }

    try {
      final response = await client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(50);

      final list = (response as List<dynamic>)
          .map(
            (json) =>
                NotificationItemModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();

      unreadCountNotifier.value = list.where((n) => !n.isRead).length;
      return list;
    } catch (e) {
      debugPrint('Notice fetchNotifications: $e');
      throw const DatabaseException(
        'Gagal memuat notifikasi. Pastikan migrasi database F16 sudah dijalankan.',
      );
    }
  }

  Future<int> refreshUnreadCount(String? userId) async {
    final client = _client;
    if (client == null || userId == null || userId.isEmpty) {
      unreadCountNotifier.value = 0;
      return 0;
    }

    try {
      final response = await client
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false);
      final count = (response as List<dynamic>).length;
      unreadCountNotifier.value = count;
      return count;
    } catch (e) {
      debugPrint('Notice refreshUnreadCount: $e');
      unreadCountNotifier.value = 0;
      return 0;
    }
  }

  Future<void> markAsRead(String userId, String notificationId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;

    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId)
          .eq('user_id', userId);
      await refreshUnreadCount(userId);
    } catch (e) {
      debugPrint('Notice markAsRead: $e');
    }
  }

  Future<void> markAllAsRead(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;

    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
      unreadCountNotifier.value = 0;
    } catch (e) {
      debugPrint('Notice markAllAsRead: $e');
    }
  }

  /// Memastikan notifikasi pembayaran berhasil tercatat di tabel `notifications`
  /// dan memperbarui badge lonceng notifikasi di dalam aplikasi.
  Future<void> ensurePaymentSuccessNotification({
    required String userId,
    required String type,
    required String title,
    required String body,
    required String referenceId,
  }) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;

    try {
      final existing = await client
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('reference_id', referenceId)
          .eq('type', type)
          .limit(1);

      if ((existing as List<dynamic>).isEmpty) {
        await client.from('notifications').insert({
          'user_id': userId,
          'type': type,
          'title': title,
          'body': body,
          'reference_id': referenceId,
        });
        await LocalNotificationService().showInstantNotification(
          id: referenceId.hashCode & 0x7FFFFFFF,
          title: title,
          body: body,
          payload: '$type:$referenceId',
        );
      }
      await refreshUnreadCount(userId);
    } catch (e) {
      debugPrint('Notice ensurePaymentSuccessNotification: $e');
    }
  }

  /// Menjadwalkan notifikasi sistem untuk pengingat yang akan datang, dan
  /// mencatat pengingat aktif yang sudah jatuh tempo ke tabel `notifications`
  /// agar muncul di tab Notifikasi & badge lonceng.
  Future<void> syncCareReminders(
    String userId, {
    List<CareReminderModel>? reminders,
  }) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;

    try {
      final list = reminders ?? await fetchReminders(userId);
      await LocalNotificationService().syncReminders(list);

      final now = DateTime.now();
      var insertedAny = false;

      for (final reminder in list) {
        if (!reminder.isActive || reminder.isCompleted) continue;
        if (reminder.scheduledAt.toLocal().isAfter(now)) continue;

        final refId =
            'reminder:${reminder.id}:${reminder.scheduledAt.toUtc().toIso8601String()}';
        final existing = await client
            .from('notifications')
            .select('id')
            .eq('user_id', userId)
            .eq('type', 'reminder')
            .eq('reference_id', refId)
            .limit(1);

        if ((existing as List<dynamic>).isEmpty) {
          final title = 'Waktunya ${reminder.activityLabel}: ${reminder.title}';
          final body =
              reminder.notes != null && reminder.notes!.trim().isNotEmpty
              ? '${reminder.plantName} — ${reminder.notes!.trim()}'
              : 'Tanaman ${reminder.plantName} sudah waktunya dirawat sesuai jadwal.';

          await client.from('notifications').insert({
            'user_id': userId,
            'type': 'reminder',
            'title': title,
            'body': body,
            'reference_id': refId,
          });
          insertedAny = true;
        }
      }

      if (insertedAny) {
        await refreshUnreadCount(userId);
      }
    } catch (e) {
      debugPrint('Notice syncCareReminders: $e');
    }
  }
}
