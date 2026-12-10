import 'enums.dart';

class User {
  final String id;
  final String studentNumber;
  final String email;
  final String name;
  final UserRole role;
  final UserStatus status;
  final String? department;
  final String? course;
  final int? year;
  final String? phone;
  final String? avatarUrl;
  final int borrowLimit;
  final String studyStatus;
  final bool leaveBorrowingAllowed;
  final bool alumniBorrowingAllowed;
  final DateTime? enrollmentStart;
  final DateTime? enrollmentEnd;
  final DateTime? leaveUntil;
  final bool hasAccount;
  final String? accountStatus;
  final bool temporaryPasswordAvailable;
  final bool mustChangePassword;
  final DateTime? lastLoginAt;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.studentNumber,
    required this.email,
    required this.name,
    required this.role,
    required this.status,
    required this.borrowLimit,
    this.studyStatus = 'active',
    this.leaveBorrowingAllowed = false,
    this.alumniBorrowingAllowed = false,
    this.enrollmentStart,
    this.enrollmentEnd,
    this.leaveUntil,
    this.hasAccount = false,
    this.accountStatus,
    this.temporaryPasswordAvailable = false,
    this.mustChangePassword = false,
    required this.createdAt,
    this.department,
    this.course,
    this.year,
    this.phone,
    this.avatarUrl,
    this.lastLoginAt,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id:            j['id'] as String,
        studentNumber: j['student_number'] as String,
        email:         j['email'] as String? ?? '',
        name:          j['name'] as String,
        role:          UserRole.parse(j['role'] as String?),
        status:        UserStatus.parse(j['status'] as String?),
        department:    j['department'] as String?,
        course:        j['course'] as String?,
        year:          (j['year'] as num?)?.toInt(),
        phone:         j['phone'] as String?,
        avatarUrl:     j['avatar_url'] as String?,
        borrowLimit:   (j['borrow_limit'] as num?)?.toInt() ?? 3,
        studyStatus:   j['study_status'] as String? ?? 'active',
        leaveBorrowingAllowed:  j['leave_borrowing_allowed'] as bool? ?? false,
        alumniBorrowingAllowed: j['alumni_borrowing_allowed'] as bool? ?? false,
        enrollmentStart: _parseDate(j['enrollment_start']),
        enrollmentEnd:   _parseDate(j['enrollment_end']),
        leaveUntil:      _parseDate(j['leave_until']),
        hasAccount:      j['has_account'] as bool? ?? false,
        accountStatus:   j['account_status'] as String?,
        temporaryPasswordAvailable: j['temporary_password_available'] as bool? ?? false,
        mustChangePassword: j['must_change_password'] as bool? ?? false,
        lastLoginAt:   _parseDate(j['last_login_at']),
        createdAt:     _parseDate(j['created_at']) ?? DateTime.now(),
      );

  bool get isStudent   => role == UserRole.student;
  bool get isLibrarian => role == UserRole.librarian;
  bool get isAdmin     => role == UserRole.admin;
  bool get isStaff     => isLibrarian || isAdmin;
  bool get isBlocked   => status == UserStatus.blocked;
  bool get isActive    => status == UserStatus.active;

  bool get canBorrow {
    if (studyStatus == 'active') return true;
    if (studyStatus == 'temporary_leave' && leaveBorrowingAllowed) return true;
    if (studyStatus == 'graduated' && alumniBorrowingAllowed) return true;
    if (studyStatus != 'short_term' ||
        enrollmentStart == null ||
        enrollmentEnd == null) {
      return false;
    }
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final start = DateTime(
      enrollmentStart!.year,
      enrollmentStart!.month,
      enrollmentStart!.day,
    );
    final end = DateTime(
      enrollmentEnd!.year,
      enrollmentEnd!.month,
      enrollmentEnd!.day,
    );
    return !day.isBefore(start) && !day.isAfter(end);
  }

  String get studyStatusLabel => switch (studyStatus) {
        'active' => 'Active',
        'short_term' => 'Short-Term Student',
        'temporary_leave' => 'Temporary Leave',
        'left_university' => 'Left University',
        'graduated' => 'Graduated',
        'suspended' => 'Suspended',
        _ => studyStatus,
      };
}

DateTime? _parseDate(dynamic v) {
  if (v == null) return null;
  if (v is String) return DateTime.tryParse(v)?.toLocal();
  return null;
}
