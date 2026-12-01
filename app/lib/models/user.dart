class User {
  final int id;
  final String email;
  final String name;
  final String role;
  final String? theme;
  final int? defaultMeetingDuration;
  final bool isActive;
  final String createdAt;

  User({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.theme,
    this.defaultMeetingDuration,
    this.isActive = true,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      email: json['email'],
      name: json['name'],
      role: json['role'],
      theme: json['theme'],
      defaultMeetingDuration: json['default_meeting_duration'],
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] ?? '',
    );
  }

  bool get isTeacher => role == 'teacher';
  bool get isAdmin => role == 'admin';
  bool get isStudent => role == 'student';
}
