class Classroom {
  final int id;
  final String name;
  final String? description;
  final String joinCode;
  final int createdBy;
  final String? creatorName;
  final String? startDate;
  final String? endDate;
  final String createdAt;
  final int? memberCount;
  final String? role;

  Classroom({
    required this.id,
    required this.name,
    this.description,
    required this.joinCode,
    required this.createdBy,
    this.creatorName,
    this.startDate,
    this.endDate,
    required this.createdAt,
    this.memberCount,
    this.role,
  });

  factory Classroom.fromJson(Map<String, dynamic> json) {
    return Classroom(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      joinCode: json['join_code'] ?? '',
      createdBy: json['created_by'] ?? 0,
      creatorName: json['creator_name'],
      startDate: json['start_date'],
      endDate: json['end_date'],
      createdAt: json['created_at'] ?? '',
      memberCount: json['member_count'],
      role: json['role'],
    );
  }
}

class Assignment {
  final int id;
  final int classroomId;
  final String title;
  final String? description;
  final String? dueDate;
  final int maxPoints;
  final String createdAt;
  final String? status;
  final int? grade;
  final String? feedback;

  Assignment({
    required this.id,
    required this.classroomId,
    required this.title,
    this.description,
    this.dueDate,
    required this.maxPoints,
    required this.createdAt,
    this.status,
    this.grade,
    this.feedback,
  });

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id'],
      classroomId: json['classroom_id'],
      title: json['title'],
      description: json['description'],
      dueDate: json['due_date'],
      maxPoints: json['max_points'] ?? 100,
      createdAt: json['created_at'] ?? '',
      status: json['submission_status'],
      grade: json['grade'],
      feedback: json['feedback'],
    );
  }
}

class Meeting {
  final int id;
  final int classroomId;
  final String title;
  final String? scheduledAt;
  final int duration;
  final String? jitsiRoomName;
  final String? jitsiUrl;
  final bool isActive;
  final String createdAt;
  final String? creatorName;
  final String? code;

  Meeting({
    required this.id,
    required this.classroomId,
    required this.title,
    this.scheduledAt,
    required this.duration,
    this.jitsiRoomName,
    this.jitsiUrl,
    required this.isActive,
    required this.createdAt,
    this.creatorName,
    this.code,
  });

  factory Meeting.fromJson(Map<String, dynamic> json) {
    return Meeting(
      id: json['id'],
      classroomId: json['classroom_id'],
      title: json['title'],
      scheduledAt: json['scheduled_at'],
      duration: json['duration'] ?? 60,
      jitsiRoomName: json['jitsi_room_name'],
      jitsiUrl: json['jitsi_url'],
      isActive: json['is_active'] ?? false,
      createdAt: json['created_at'] ?? '',
      creatorName: json['creator_name'],
      code: json['code'],
    );
  }
}

class AppNotification {
  final int id;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final String createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'],
      type: json['type'] ?? '',
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      isRead: json['is_read'] ?? false,
      createdAt: json['created_at'] ?? '',
    );
  }
}
