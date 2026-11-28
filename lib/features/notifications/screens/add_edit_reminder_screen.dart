import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/auth_text_field.dart';
import '../models/notification_models.dart';
import '../services/notification_service.dart';

class AddEditReminderScreen extends StatefulWidget {
  final String userId;
  final CareReminderModel? reminderToEdit;

  const AddEditReminderScreen({
    super.key,
    required this.userId,
    this.reminderToEdit,
  });

  @override
  State<AddEditReminderScreen> createState() => _AddEditReminderScreenState();
}

class _AddEditReminderScreenState extends State<AddEditReminderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notificationService = NotificationService();

  late final TextEditingController _plantNameController;
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  late String _activityType;
  late String _repeatRule;
  late DateTime _scheduledAt;
  late bool _isActive;
  bool _isSaving = false;

  static const Map<String, String> _activityOptions = {
    'siram': 'Penyiraman',
    'pupuk': 'Pemupukan',
    'semprot_hama': 'Semprot Hama / Jamur',
    'pangkas': 'Pemangkasan Daun',
    'repotting': 'Ganti Pot / Media Tanam',
    'lainnya': 'Perawatan Lainnya',
  };

  static const Map<String, String> _repeatOptions = {
    'none': 'Sekali Saja',
    'daily': 'Setiap Hari',
    'every_2_days': 'Setiap 2 Hari',
    'weekly': 'Setiap Minggu',
    'biweekly': 'Setiap 2 Minggu',
    'monthly': 'Setiap Bulan',
  };

  @override
  void initState() {
    super.initState();
    final r = widget.reminderToEdit;
    _plantNameController = TextEditingController(text: r?.plantName ?? '');
    _titleController = TextEditingController(text: r?.title ?? '');
    _notesController = TextEditingController(text: r?.notes ?? '');
    _activityType = r?.activityType ?? 'siram';
    _repeatRule = r?.repeatRule ?? 'weekly';
    _scheduledAt =
        r?.scheduledAt ?? DateTime.now().add(const Duration(hours: 2));
    _isActive = r?.isActive ?? true;
  }

  @override
  void dispose() {
    _plantNameController.dispose();
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(now) ? now : _scheduledAt,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() {
        _scheduledAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _scheduledAt.hour,
          _scheduledAt.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked != null) {
      setState(() {
        _scheduledAt = DateTime(
          _scheduledAt.year,
          _scheduledAt.month,
          _scheduledAt.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);

    try {
      if (widget.reminderToEdit != null) {
        final updated = widget.reminderToEdit!.copyWith(
          plantName: _plantNameController.text.trim(),
          activityType: _activityType,
          title: _titleController.text.trim(),
          notes: _notesController.text.trim().isNotEmpty
              ? _notesController.text.trim()
              : null,
          scheduledAt: _scheduledAt,
          repeatRule: _repeatRule,
          isActive: _isActive,
        );
        await _notificationService.updateReminder(updated);
      } else {
        await _notificationService.createReminder(
          userId: widget.userId,
          plantName: _plantNameController.text.trim(),
          activityType: _activityType,
          title: _titleController.text.trim(),
          notes: _notesController.text.trim().isNotEmpty
              ? _notesController.text.trim()
              : null,
          scheduledAt: _scheduledAt,
          repeatRule: _repeatRule,
          isActive: _isActive,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.reminderToEdit != null
                ? 'Pengingat perawatan berhasil diperbarui.'
                : 'Pengingat perawatan berhasil dibuat.',
          ),
          backgroundColor: AppTheme.forest,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _formatDate(DateTime dt) {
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
    return '${dt.day} ${months[dt.month]} ${dt.year}';
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WIB';
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.reminderToEdit != null;

    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: Text(
          isEditing ? 'Ubah Pengingat Rawat' : 'Tambah Pengingat Rawat',
          style: const TextStyle(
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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthTextField(
                  controller: _plantNameController,
                  label: 'Nama Tanaman',
                  hintText: 'Contoh: Monstera Deliciosa',
                  prefixIcon: Icons.eco_outlined,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Nama tanaman wajib diisi'
                      : null,
                ),
                const SizedBox(height: 16),

                const Text(
                  'Jenis Aktivitas Perawatan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF101F16),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDCE4DD)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _activityType,
                      isExpanded: true,
                      items: _activityOptions.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _activityType = val);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                AuthTextField(
                  controller: _titleController,
                  label: 'Judul Pengingat',
                  hintText: 'Contoh: Siram pagi & cek kelembapan media',
                  prefixIcon: Icons.title,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Judul pengingat wajib diisi'
                      : null,
                ),
                const SizedBox(height: 16),

                const Text(
                  'Jadwal Tanggal & Waktu (Waktu Lokal Perangkat)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF101F16),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF101F16),
                          side: const BorderSide(color: Color(0xFFDCE4DD)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.calendar_today,
                          size: 18,
                          color: AppTheme.forest,
                        ),
                        label: Text(_formatDate(_scheduledAt)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF101F16),
                          side: const BorderSide(color: Color(0xFFDCE4DD)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.access_time,
                          size: 18,
                          color: AppTheme.forest,
                        ),
                        label: Text(_formatTime(_scheduledAt)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                const Text(
                  'Frekuensi Pengulangan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF101F16),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDCE4DD)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _repeatRule,
                      isExpanded: true,
                      items: _repeatOptions.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _repeatRule = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                AuthTextField(
                  controller: _notesController,
                  label: 'Catatan Tambahan (Opsional)',
                  hintText: 'Contoh: Campurkan 5ml pupuk cair per liter air',
                  prefixIcon: Icons.notes_outlined,
                ),
                const SizedBox(height: 16),

                SwitchListTile(
                  title: const Text(
                    'Aktifkan Pengingat',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Pengingat aktif akan tampil pada daftar jadwal perawatan Anda',
                    style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
                  ),
                  value: _isActive,
                  activeThumbColor: AppTheme.forest,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (val) => setState(() => _isActive = val),
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _isSaving ? null : _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forest,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          isEditing ? 'Simpan Perubahan' : 'Simpan Pengingat',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
