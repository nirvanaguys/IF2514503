class CareReminderModel {
  final String id;
  final String userId;
  final String plantName;
  final String activityType;
  final String title;
  final String? notes;
  final DateTime scheduledAt;
  final String repeatRule;
  final bool isActive;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CareReminderModel({
    required this.id,
    required this.userId,
    required this.plantName,
    required this.activityType,
    required this.title,
    this.notes,
    required this.scheduledAt,
    this.repeatRule = 'none',
    this.isActive = true,
    this.isCompleted = false,
    this.completedAt,
    this.createdAt,
    this.updatedAt,
  });

  String get activityLabel {
    switch (activityType) {
      case 'siram':
        return 'Penyiraman';
      case 'pupuk':
        return 'Pemupukan';
      case 'semprot_hama':
        return 'Semprot Hama';
      case 'pangkas':
        return 'Pemangkasan';
      case 'repotting':
        return 'Ganti Pot';
      default:
        return 'Perawatan Lainnya';
    }
  }

  String get repeatLabel {
    switch (repeatRule) {
      case 'daily':
        return 'Setiap Hari';
      case 'every_2_days':
        return 'Setiap 2 Hari';
      case 'weekly':
        return 'Setiap Minggu';
      case 'biweekly':
        return 'Setiap 2 Minggu';
      case 'monthly':
        return 'Setiap Bulan';
      case 'none':
      default:
        return 'Sekali Saja';
    }
  }

  bool get isOverdue =>
      isActive && !isCompleted && scheduledAt.isBefore(DateTime.now());

  factory CareReminderModel.fromJson(Map<String, dynamic> json) {
    return CareReminderModel(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      plantName: json['plant_name'] as String? ?? 'Tanaman',
      activityType: json['activity_type'] as String? ?? 'siram',
      title: json['title'] as String? ?? 'Pengingat Perawatan',
      notes: json['notes'] as String?,
      scheduledAt: json['scheduled_at'] != null
          ? (DateTime.tryParse(json['scheduled_at'] as String)?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
      repeatRule: json['repeat_rule'] as String? ?? 'none',
      isActive: json['is_active'] as bool? ?? true,
      isCompleted: json['is_completed'] as bool? ?? false,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)?.toLocal()
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'user_id': userId,
      'plant_name': plantName,
      'activity_type': activityType,
      'title': title,
      'notes': notes,
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'repeat_rule': repeatRule,
      'is_active': isActive,
      'is_completed': isCompleted,
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  CareReminderModel copyWith({
    String? plantName,
    String? activityType,
    String? title,
    String? notes,
    DateTime? scheduledAt,
    String? repeatRule,
    bool? isActive,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    return CareReminderModel(
      id: id,
      userId: userId,
      plantName: plantName ?? this.plantName,
      activityType: activityType ?? this.activityType,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      repeatRule: repeatRule ?? this.repeatRule,
      isActive: isActive ?? this.isActive,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}

class NotificationItemModel {
  final String id;
  final String userId;
  final String type;
  final String title;
  final String body;
  final String? referenceId;
  final bool isRead;
  final DateTime createdAt;

  const NotificationItemModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    this.referenceId,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationItemModel.fromJson(Map<String, dynamic> json) {
    return NotificationItemModel(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      type: json['type'] as String? ?? 'system',
      title: json['title'] as String? ?? 'Notifikasi',
      body: json['body'] as String? ?? '',
      referenceId: json['reference_id'] as String?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'] as String)?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }

  NotificationItemModel copyWith({bool? isRead}) {
    return NotificationItemModel(
      id: id,
      userId: userId,
      type: type,
      title: title,
      body: body,
      referenceId: referenceId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
