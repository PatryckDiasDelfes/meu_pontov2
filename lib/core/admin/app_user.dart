enum AppUserRole { admin, member }

enum AppUserStatus { pending, active, blocked }

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.status,
    required this.createdAt,
    this.isPrincipal = false,
    this.lastSeenAt,
  });

  final String id;
  final String email;
  final String displayName;
  final AppUserRole role;
  final AppUserStatus status;
  final DateTime createdAt;
  final bool isPrincipal;
  final DateTime? lastSeenAt;

  bool get isAdmin => role == AppUserRole.admin;
  bool get canUseApp => status == AppUserStatus.active;

  /// Considered "using now" if last seen within 15 minutes.
  bool get isUsingNow {
    final last = lastSeenAt;
    if (last == null) return false;
    return DateTime.now().difference(last) <= const Duration(minutes: 15);
  }

  AppUser copyWith({
    String? displayName,
    AppUserRole? role,
    AppUserStatus? status,
    bool? isPrincipal,
    DateTime? lastSeenAt,
    bool clearLastSeen = false,
  }) {
    return AppUser(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      status: status ?? this.status,
      createdAt: createdAt,
      isPrincipal: isPrincipal ?? this.isPrincipal,
      lastSeenAt: clearLastSeen ? null : (lastSeenAt ?? this.lastSeenAt),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'role': role.name,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'isPrincipal': isPrincipal,
    'lastSeenAt': lastSeenAt?.toIso8601String(),
  };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String? ?? '',
    role: AppUserRole.values.firstWhere(
      (e) => e.name == json['role'],
      orElse: () => AppUserRole.member,
    ),
    status: AppUserStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => AppUserStatus.pending,
    ),
    createdAt: DateTime.parse(json['createdAt'] as String),
    isPrincipal: json['isPrincipal'] as bool? ?? false,
    lastSeenAt: json['lastSeenAt'] == null
        ? null
        : DateTime.tryParse(json['lastSeenAt'] as String),
  );
}
