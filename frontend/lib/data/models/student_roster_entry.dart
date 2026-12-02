class StudentRosterEntry {
  final String studentNumber;
  final String name;
  final String email;
  final String? department;
  final String? course;
  final int? year;
  final bool hasAccount;
  final String? accountStatus;

  const StudentRosterEntry({
    required this.studentNumber,
    required this.name,
    required this.email,
    required this.hasAccount,
    this.department,
    this.course,
    this.year,
    this.accountStatus,
  });

  factory StudentRosterEntry.fromJson(Map<String, dynamic> json) =>
      StudentRosterEntry(
        studentNumber: json['student_number'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        department: json['department'] as String?,
        course: json['course'] as String?,
        year: (json['year'] as num?)?.toInt(),
        hasAccount: json['has_account'] as bool? ?? false,
        accountStatus: json['account_status'] as String?,
      );
}
