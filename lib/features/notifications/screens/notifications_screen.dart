import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/services/auth_service.dart';
import '../models/notification_models.dart';
import '../services/notification_service.dart';
import 'add_edit_reminder_screen.dart';

class NotificationsScreen extends StatefulWidget {
  final int initialTabIndex;

  const NotificationsScreen({super.key, this.initialTabIndex = 0});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _authService = AuthService();
  final _notificationService = NotificationService();

  List<NotificationItemModel> _notifications = [];
  List<CareReminderModel> _reminders = [];
  bool _isLoading = false;
  String? _notificationsError;
  String? _remindersError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final user = _authService.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _notifications = [];
          _reminders = [];
          _notificationsError = null;
          _remindersError = null;
          _isLoading = false;
        });
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _notificationsError = null;
      _remindersError = null;
    });

    List<NotificationItemModel> notifList = [];
    List<CareReminderModel> reminderList = [];
    String? notifErr;
    String? remErr;

    try {
      reminderList = await _notificationService.fetchReminders(user.id);
      await _notificationService.syncCareReminders(
        user.id,
        reminders: reminderList,
      );
    } catch (e) {
      remErr = e.toString();
    }

    try {
      notifList = await _notificationService.fetchNotifications(user.id);
    } catch (e) {
      notifErr = e.toString();
    }

    if (mounted) {
      setState(() {
        _notifications = notifList;
        _reminders = reminderList;
        _notificationsError = notifErr;
        _remindersError = remErr;
        _isLoading = false;
      });
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddEditReminder([CareReminderModel? reminder]) async {
    final user = _authService.currentUser;
    if (user == null) {
      _showMessage('Silakan masuk akun untuk membuat pengingat perawatan.');
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            AddEditReminderScreen(userId: user.id, reminderToEdit: reminder),
      ),
    );

    if (saved == true) {
      _loadAll();
    }
  }

  Future<void> _handleToggleActive(
    CareReminderModel reminder,
    bool active,
  ) async {
    try {
      final updated = await _notificationService.toggleReminderActive(
        reminder,
        active,
      );
      if (!mounted) return;
      setState(() {
        final idx = _reminders.indexWhere((r) => r.id == reminder.id);
        if (idx >= 0) _reminders[idx] = updated;
      });
      _showMessage(
        active ? 'Pengingat diaktifkan.' : 'Pengingat dinonaktifkan.',
      );
    } catch (e) {
      if (mounted) _showMessage(e.toString());
    }
  }

  Future<void> _handleToggleCompleted(
    CareReminderModel reminder,
    bool completed,
  ) async {
    try {
      await _notificationService.toggleReminderCompleted(reminder, completed);
      if (!mounted) return;
      _showMessage(
        completed && reminder.repeatRule != 'none'
            ? 'Selesai dicatat! Jadwal dimajukan ke siklus berikutnya.'
            : (completed
                  ? 'Perawatan ditandai selesai.'
                  : 'Status selesai dibatalkan.'),
      );
      _loadAll();
    } catch (e) {
      if (mounted) _showMessage(e.toString());
    }
  }

  Future<void> _handleDeleteReminder(CareReminderModel reminder) async {
    final user = _authService.currentUser;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pengingat?'),
        content: Text(
          'Pengingat "${reminder.title}" untuk ${reminder.plantName} akan dihapus permanen.',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _notificationService.deleteReminder(user.id, reminder.id);
      if (!mounted) return;
      setState(() => _reminders.removeWhere((r) => r.id == reminder.id));
      _showMessage('Pengingat berhasil dihapus.');
    } catch (e) {
      if (mounted) _showMessage(e.toString());
    }
  }

  Future<void> _handleMarkAllRead() async {
    final user = _authService.currentUser;
    if (user == null) return;

    await _notificationService.markAllAsRead(user.id);
    if (!mounted) return;
    setState(() {
      _notifications = _notifications
          .map((n) => n.copyWith(isRead: true))
          .toList();
    });
    _showMessage('Semua notifikasi ditandai sudah dibaca.');
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[dt.month]} ${dt.year}, '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  IconData _activityIcon(String type) {
    switch (type) {
      case 'siram':
        return Icons.water_drop_outlined;
      case 'pupuk':
        return Icons.science_outlined;
      case 'semprot_hama':
        return Icons.pest_control_outlined;
      case 'pangkas':
        return Icons.content_cut;
      case 'repotting':
        return Icons.yard_outlined;
      default:
        return Icons.eco_outlined;
    }
  }

  IconData _notificationIcon(String type) {
    switch (type) {
      case 'order':
        return Icons.local_shipping_outlined;
      case 'payment':
        return Icons.payments_outlined;
      case 'diagnosis':
        return Icons.document_scanner_outlined;
      case 'reminder':
        return Icons.alarm;
      case 'subscription':
        return Icons.workspace_premium_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = _authService.isAuthenticated;
    final hasUnread = _notifications.any((n) => !n.isRead);

    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: const Text(
          'Notifikasi & Pengingat',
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
        actions: [
          if (isLoggedIn && _tabController.index == 0 && hasUnread)
            TextButton(
              onPressed: _handleMarkAllRead,
              child: const Text(
                'Baca Semua',
                style: TextStyle(
                  color: AppTheme.forest,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.forest,
          unselectedLabelColor: AppTheme.mutedText,
          indicatorColor: AppTheme.forest,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
          tabs: const [
            Tab(text: 'Notifikasi'),
            Tab(text: 'Pengingat Rawat'),
          ],
        ),
      ),
      body: !isLoggedIn
          ? _buildGuestPrompt()
          : _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [_buildNotificationsTab(), _buildRemindersTab()],
            ),
      floatingActionButton: isLoggedIn && _tabController.index == 1
          ? FloatingActionButton.extended(
              onPressed: () => _openAddEditReminder(),
              backgroundColor: AppTheme.forest,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text(
                'Pengingat Baru',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
    );
  }

  Widget _buildGuestPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.softGreen,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(
                Icons.notifications_active_outlined,
                size: 40,
                color: AppTheme.forest,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Masuk untuk Melihat Notifikasi & Jadwal Rawat',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF101F16),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Simpan pengingat siram & pemupukan serta pantau pembaruan pesanan pada akun DaunKu Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute(
                        builder: (context) => const LoginScreen(),
                      ),
                    )
                    .then((_) => _loadAll());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.forest,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Masuk Sekarang',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationsTab() {
    if (_notificationsError != null) {
      return _buildErrorState(_notificationsError!);
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner status push notification secara jujur
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF9A6700).withValues(alpha: 0.25),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: Color(0xFF9A6700)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Notifikasi dalam aplikasi aktif. Push notification perangkat (FCM) belum diaktifkan dan memerlukan konfigurasi Firebase server.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF664000),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_notifications.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.softGreen,
                      borderRadius: BorderRadius.circular(36),
                    ),
                    child: const Icon(
                      Icons.notifications_none,
                      size: 36,
                      color: AppTheme.forest,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Belum Ada Notifikasi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF101F16),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pembaruan status pesanan, pembayaran, dan kuota akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                  ),
                ],
              ),
            )
          else
            ..._notifications.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: item.isRead ? Colors.white : AppTheme.paleGreen,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: item.isRead
                        ? const Color(0xFFE8EEE9)
                        : AppTheme.forest.withValues(alpha: 0.25),
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    if (!item.isRead) {
                      final user = _authService.currentUser;
                      if (user != null) {
                        await _notificationService.markAsRead(user.id, item.id);
                        if (!mounted) return;
                        setState(() {
                          final idx = _notifications.indexWhere(
                            (n) => n.id == item.id,
                          );
                          if (idx >= 0) {
                            _notifications[idx] = item.copyWith(isRead: true);
                          }
                        });
                      }
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.softGreen,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _notificationIcon(item.type),
                            color: AppTheme.forest,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: TextStyle(
                                        fontWeight: item.isRead
                                            ? FontWeight.w600
                                            : FontWeight.w700,
                                        fontSize: 14,
                                        color: const Color(0xFF101F16),
                                      ),
                                    ),
                                  ),
                                  if (!item.isRead)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppTheme.forest,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.body,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF333333),
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _formatDateTime(item.createdAt),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRemindersTab() {
    if (_remindersError != null) {
      return _buildErrorState(_remindersError!);
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _reminders.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(32),
              children: [
                const SizedBox(height: 40),
                Center(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppTheme.softGreen,
                      borderRadius: BorderRadius.circular(40),
                    ),
                    child: const Icon(
                      Icons.event_note_outlined,
                      size: 40,
                      color: AppTheme.forest,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Belum Ada Pengingat Perawatan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF101F16),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Catat jadwal penyiraman, pemupukan, dan perawatan berkala agar tanaman tetap sehat.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                ),
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton.icon(
                    onPressed: () => _openAddEditReminder(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.forest,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Buat Pengingat Pertama'),
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: _reminders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final r = _reminders[index];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: r.isOverdue
                          ? const Color(0xFFC62828).withValues(alpha: 0.4)
                          : const Color(0xFFE8EEE9),
                    ),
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
                              color: r.isCompleted
                                  ? const Color(0xFFEFF3EE)
                                  : AppTheme.softGreen,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _activityIcon(r.activityType),
                              color: r.isCompleted
                                  ? AppTheme.mutedText
                                  : AppTheme.forest,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    decoration: r.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: r.isCompleted
                                        ? AppTheme.mutedText
                                        : const Color(0xFF101F16),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.plantName} • ${r.activityLabel}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: r.isActive,
                            activeThumbColor: AppTheme.forest,
                            onChanged: (val) => _handleToggleActive(r, val),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _metaPill(
                            Icons.schedule,
                            _formatDateTime(r.scheduledAt),
                            isWarning: r.isOverdue,
                          ),
                          _metaPill(Icons.repeat, r.repeatLabel),
                          if (r.isCompleted)
                            _metaPill(
                              Icons.check_circle_outline,
                              'Selesai',
                              isSuccess: true,
                            ),
                        ],
                      ),
                      if (r.notes != null && r.notes!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          r.notes!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF444444),
                          ),
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () =>
                                _handleToggleCompleted(r, !r.isCompleted),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.forest,
                              side: const BorderSide(color: AppTheme.forest),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: Icon(
                              r.isCompleted ? Icons.undo : Icons.check,
                              size: 16,
                            ),
                            label: Text(
                              r.isCompleted
                                  ? 'Batal Selesai'
                                  : 'Tandai Selesai',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Ubah',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: AppTheme.forest,
                            ),
                            onPressed: () => _openAddEditReminder(r),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: Color(0xFFC62828),
                            ),
                            onPressed: () => _handleDeleteReminder(r),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _metaPill(
    IconData icon,
    String text, {
    bool isWarning = false,
    bool isSuccess = false,
  }) {
    final bgColor = isWarning
        ? const Color(0xFFFFDAD6)
        : (isSuccess ? AppTheme.softGreen : const Color(0xFFEFF3EE));
    final fgColor = isWarning
        ? const Color(0xFF93000A)
        : (isSuccess ? AppTheme.forest : AppTheme.mutedText);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Color(0xFFC62828)),
            const SizedBox(height: 12),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF333333)),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadAll,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.forest,
                foregroundColor: Colors.white,
              ),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
