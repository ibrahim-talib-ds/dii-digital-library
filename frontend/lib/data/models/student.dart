class Student {
  final String studentNumber;
  final String name;
  final String? email;
  final String? department;
  final String? course;
  final int? year;
  final String studyStatus;
  final int borrowLimit;
  final bool leaveBorrowingAllowed;
  final bool alumniBorrowingAllowed;
  final DateTime? enrollmentStart;
  final DateTime? enrollmentEnd;
  final DateTime? leaveUntil;
  final bool hasAccount;
  final String? accountStatus;

  const Student({
    required this.studentNumber,
    required this.name,
    required this.studyStatus,
    required this.borrowLimit,
    required this.leaveBorrowingAllowed,
    required this.alumniBorrowingAllowed,
    required this.hasAccount,
    this.email,
    this.department,
    this.course,
    this.year,
    this.enrollmentStart,
    this.enrollmentEnd,
    this.leaveUntil,
    this.accountStatus,
  });

  factory Student.fromJson(Map<String, dynamic> json) => Student(
    studentNumber: json['student_number'] as String,
    name: json['name'] as String,
    email: json['email'] as String?,
    department: json['department'] as String?,
    course: json['course'] as String?,
    year: (json['year'] as num?)?.toInt(),
    studyStatus: json['study_status'] as String? ?? 'active',
    borrowLimit: (json['borrow_limit'] as num?)?.toInt() ?? 3,
    leaveBorrowingAllowed: json['leave_borrowing_allowed'] as bool? ?? false,
    alumniBorrowingAllowed: json['alumni_borrowing_allowed'] as bool? ?? false,
    enrollmentStart: _date(json['enrollment_start']),
    enrollmentEnd: _date(json['enrollment_end']),
    leaveUntil: _date(json['leave_until']),
    hasAccount: json['has_account'] as bool? ?? false,
    accountStatus: json['account_status'] as String?,
  );

  static DateTime? _date(dynamic value) =>
      value is String ? DateTime.tryParse(value) : null;

  bool get canBorrow {
    if (studyStatus == 'active') return true;
    if (studyStatus == 'temporary_leave' && leaveBorrowingAllowed) return true;
    if (studyStatus == 'graduated' && alumniBorrowingAllowed) return true;
    if (studyStatus != 'short_term' ||
        enrollmentStart == null ||
        enrollmentEnd == null)
      return false;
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
