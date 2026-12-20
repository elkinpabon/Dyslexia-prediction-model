/// Perfil del usuario
class UserProfile {
  final String id;
  final String name;
  final int age;
  final DateTime createdAt;
  final int totalActivitiesCompleted;
  final Map<String, int> activityCounts;
  final String? username;
  final String? email;
  final bool isTeacher;

  UserProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.createdAt,
    this.totalActivitiesCompleted = 0,
    Map<String, int>? activityCounts,
    this.username,
    this.email,
    this.isTeacher = false,
  }) : activityCounts = activityCounts ?? {};

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'createdAt': createdAt.toIso8601String(),
    'totalActivitiesCompleted': totalActivitiesCompleted,
    'activityCounts': activityCounts,
    'username': username,
    'email': email,
    'isTeacher': isTeacher,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'],
    name: json['name'],
    age: json['age'],
    createdAt: DateTime.parse(json['createdAt']),
    totalActivitiesCompleted: json['totalActivitiesCompleted'] ?? 0,
    activityCounts: Map<String, int>.from(json['activityCounts'] ?? {}),
    username: json['username'] as String?,
    email: json['email'] as String?,
    isTeacher: json['isTeacher'] == true,
  );

  factory UserProfile.fromServer(Map<String, dynamic> json) => UserProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    age: (json['age'] as num).toInt(),
    createdAt: DateTime.parse(
      (json['created_at'] as String).endsWith('Z')
          ? json['created_at'] as String
          : '${json['created_at']}Z',
    ),
    username: json['username'] as String?,
    email: json['email'] as String?,
    isTeacher: json['is_teacher'] == true,
  );

  UserProfile copyWith({
    String? name,
    int? age,
    int? totalActivitiesCompleted,
    Map<String, int>? activityCounts,
    bool? isTeacher,
  }) => UserProfile(
    id: id,
    name: name ?? this.name,
    age: age ?? this.age,
    createdAt: createdAt,
    totalActivitiesCompleted:
        totalActivitiesCompleted ?? this.totalActivitiesCompleted,
    activityCounts: activityCounts ?? this.activityCounts,
    username: username,
    email: email,
    isTeacher: isTeacher ?? this.isTeacher,
  );
}
