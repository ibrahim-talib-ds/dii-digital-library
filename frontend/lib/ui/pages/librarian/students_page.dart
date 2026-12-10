import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/breakpoints.dart';
import '../../../core/colors.dart';
import '../../../core/result.dart';
import '../../../data/models/user.dart';
import '../../../data/models/book.dart';
import '../../../data/repositories/books_repository.dart';
import '../../../data/repositories/borrowings_repository.dart';
import '../../../state/auth_state.dart';
import '../../../data/models/paginated.dart';
import '../../../data/repositories/users_repository.dart';
import '../../layout/responsive_shell.dart';

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key, this.initialSearch});
  final String? initialSearch;

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  final _search = TextEditingController();
  String? _status;
  late Future<Result<Paginated<User>>> _future;

  static const _statuses = <String, String>{
    'active': 'Active',
    'short_term': 'Short-Term Student',
    'temporary_leave': 'Temporary Leave',
    'left_university': 'Left University',
    'graduated': 'Graduated',
    'suspended': 'Suspended',
  };

  @override
  void initState() {
    super.initState();
    _search.text = widget.initialSearch ?? '';
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    _future = context.read<UsersRepository>().list(role: 'student', 
      search: _search.text.trim(),
      studyStatus: _status,
      size: 100,
    );
  }

  void _refresh() => setState(_load);

  Future<void> _quickRegister() async {
    final number = TextEditingController();
    final name = TextEditingController();
    final email = TextEditingController();
    final department = TextEditingController();
    final course = TextEditingController();
    final year = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, String?>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quick register student'),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(number, 'Student ID', required: true),
                  _field(name, 'Full name', required: true),
                  _field(
                    email,
                    'University email (optional)',
                    keyboard: TextInputType.emailAddress,
                  ),
                  _field(department, 'Department'),
                  _field(course, 'Programme / course'),
                  _field(year, 'Academic year', keyboard: TextInputType.number),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Confirm the university Student ID. A login account is not required; the student will be registered with Active study status.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  'number': number.text.trim(),
                  'name': name.text.trim(),
                  'email': email.text.trim(),
                  'department': department.text.trim(),
                  'course': course.text.trim(),
                  'year': year.text.trim(),
                });
              }
            },
            child: const Text('Register student'),
          ),
        ],
      ),
    );
    for (final c in [number, name, email, department, course, year]) {
      c.dispose();
    }
    if (values == null || !mounted) return;
    final yearValue = int.tryParse(values['year'] ?? '');
    final result = await context.read<UsersRepository>().quickRegisterStudent(
      studentNumber: values['number']!,
      name: values['name']!,
      email: values['email'],
      department: values['department'],
      course: values['course'],
      year: yearValue,
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _message('Student registered successfully');
        _refresh();
      case Err(:final error):
        _message(error.toString(), error: true);
    }
  }

  Future<void> _editStudent(User student) async {
    final name = TextEditingController(text: student.name);
    final email = TextEditingController(text: student.email);
    final department = TextEditingController(text: student.department ?? '');
    final course = TextEditingController(text: student.course ?? '');
    final year = TextEditingController(text: student.year?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, String?>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Edit student · ${student.studentNumber}'),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(name, 'Full name', required: true),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (student.hasAccount && text.isEmpty)
                          return 'An account email is required';
                        if (text.isNotEmpty && !text.contains('@'))
                          return 'Enter a valid email';
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'University email',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  _field(department, 'Department'),
                  _field(course, 'Programme / course'),
                  _field(year, 'Academic year', keyboard: TextInputType.number),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'email': email.text.trim(),
                  'department': department.text.trim(),
                  'course': course.text.trim(),
                  'year': year.text.trim(),
                });
              }
            },
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
    for (final controller in [name, email, department, course, year]) {
      controller.dispose();
    }
    if (values == null || !mounted) return;
    final yearValue = int.tryParse(values['year'] ?? '');
    if ((values['year'] ?? '').isNotEmpty &&
        (yearValue == null || yearValue < 1 || yearValue > 8)) {
      _message('Academic year must be between 1 and 8', error: true);
      return;
    }
    final result = await context.read<UsersRepository>().update(student.id,
      {
        'name': values['name'],
        'email': (values['email'] ?? '').isEmpty ? null : values['email'],
        'department': (values['department'] ?? '').isEmpty
            ? null
            : values['department'],
        'course': (values['course'] ?? '').isEmpty ? null : values['course'],
        'year': yearValue,
      },
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _message('Student details updated');
        _refresh();
      case Err(:final error):
        _message(error.toString(), error: true);
    }
  }

  Future<void> _createLoginAccount(User student) async {
    final email = TextEditingController(text: student.email);
    final password = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<Map<String, String>?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Create login account · ${student.studentNumber}'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: student.name,
                  readOnly: true,
                  decoration: const InputDecoration(labelText: 'Student name'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'University email',
                  ),
                  validator: (value) => value == null || !value.contains('@')
                      ? 'Enter a valid email address'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Temporary password',
                  ),
                  validator: (value) => value == null || value.length < 8
                      ? 'Use at least 8 characters'
                      : null,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Confirm this university email with the student. This links a login account to the existing student record; it does not create a duplicate student.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  'email': email.text.trim(),
                  'password': password.text,
                });
              }
            },
            child: const Text('Create account'),
          ),
        ],
      ),
    );
    email.dispose();
    password.dispose();
    if (values == null || !mounted) return;
    final result = await context.read<UsersRepository>().create(
      studentNumber: student.studentNumber,
      email: values['email']!,
      name: student.name,
      password: values['password']!,
      role: 'student',
      department: student.department,
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _message('Login account created and linked to the existing student');
        _refresh();
      case Err(:final error):
        _message(error.toString(), error: true);
    }
  }

  Future<void> _resetTemporaryPassword(User student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset student password?'),
        content: Text('A new temporary password will replace the current password for ${student.name}. Existing sessions will be signed out.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Generate password')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await context.read<UsersRepository>().resetTemporaryPassword(student.id);
    if (!mounted) return;
    switch (result) {
      case Ok(:final data):
        _refresh();
        await _showTemporaryPassword(student, data, newlyGenerated: true);
      case Err(:final error):
        _message(error.toString(), error: true);
    }
  }

  Future<void> _viewTemporaryPassword(User student) async {
    final result = await context.read<UsersRepository>().revealTemporaryPassword(student.id);
    if (!mounted) return;
    switch (result) {
      case Ok(:final data):
        await _showTemporaryPassword(student, data);
      case Err(:final error):
        _message(error.toString(), error: true);
        _refresh();
    }
  }

  Future<void> _showTemporaryPassword(User student, String password, {bool newlyGenerated = false}) async {
    var visible = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(newlyGenerated ? 'Temporary password generated' : 'Temporary password'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(student.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('Student number: ${student.studentNumber}', style: const TextStyle(color: DiiColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 16),
                TextFormField(
                  initialValue: password,
                  readOnly: true,
                  obscureText: !visible,
                  decoration: InputDecoration(
                    labelText: 'Temporary password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: visible ? 'Hide password' : 'Show password',
                      onPressed: () => setDialogState(() => visible = !visible),
                      icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('Give this password to the student. It expires after 24 hours and must be changed after login.', style: TextStyle(fontSize: 12, color: DiiColors.textSecondary)),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: password));
                if (ctx.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Temporary password copied')));
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy password'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
          ],
        ),
      ),
    );
  }

  Widget _passwordActions(User student) => Wrap(
    spacing: 2,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton.icon(
        onPressed: () => _resetTemporaryPassword(student),
        icon: const Icon(Icons.lock_reset_rounded, size: 17),
        label: const Text('Reset'),
      ),
      if (student.temporaryPasswordAvailable)
        IconButton(
          tooltip: 'Show and copy temporary password',
          onPressed: () => _viewTemporaryPassword(student),
          icon: const Icon(Icons.visibility_outlined, size: 19),
        ),
    ],
  );

  Future<void> _changeStatus(User student) async {
    var status = student.studyStatus;
    var leaveAllowed = student.leaveBorrowingAllowed;
    var alumniAllowed = student.alumniBorrowingAllowed;
    final start = TextEditingController(text: _iso(student.enrollmentStart));
    final end = TextEditingController(text: _iso(student.enrollmentEnd));
    final leaveUntil = TextEditingController(text: _iso(student.leaveUntil));
    final values = await showDialog<Map<String, String>?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Study status · ${student.studentNumber}'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Study status'),
                  items: _statuses.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => status = value);
                  },
                ),
                if (status == 'short_term') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: start,
                    decoration: const InputDecoration(
                      labelText: 'Enrolment start (YYYY-MM-DD)',
                      hintText: '2026-09-01',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: end,
                    decoration: const InputDecoration(
                      labelText: 'Enrolment end (YYYY-MM-DD)',
                      hintText: '2027-01-31',
                    ),
                  ),
                ],
                if (status == 'temporary_leave')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: leaveAllowed,
                    onChanged: (value) =>
                        setDialogState(() => leaveAllowed = value ?? false),
                    title: const Text('Allow borrowing during temporary leave'),
                    subtitle: const Text(
                      'Explicit policy exception; disabled by default.',
                    ),
                  ),
                if (status == 'temporary_leave') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: leaveUntil,
                    decoration: const InputDecoration(
                      labelText: 'Expected return (YYYY-MM-DD, optional)',
                      hintText: '2027-01-15',
                    ),
                  ),
                ],
                if (status == 'graduated')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: alumniAllowed,
                    onChanged: (value) =>
                        setDialogState(() => alumniAllowed = value ?? false),
                    title: const Text('Grant alumni borrowing privilege'),
                    subtitle: const Text(
                      'Explicit exception; disabled by default.',
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Existing loans and borrowing history will not be changed.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'study_status': status,
                'enrollment_start': start.text.trim(),
                'enrollment_end': end.text.trim(),
                'leave_until': leaveUntil.text.trim(),
                'leave_borrowing_allowed': leaveAllowed.toString(),
                'alumni_borrowing_allowed': alumniAllowed.toString(),
              }),
              child: const Text('Save status'),
            ),
          ],
        ),
      ),
    );
    start.dispose();
    end.dispose();
    leaveUntil.dispose();
    if (values == null || !mounted) return;
    final payload = <String, dynamic>{
      'study_status': values['study_status'],
      'leave_borrowing_allowed': values['leave_borrowing_allowed'] == 'true',
      'alumni_borrowing_allowed': values['alumni_borrowing_allowed'] == 'true',
    };
    if (values['study_status'] == 'temporary_leave' &&
        values['leave_until']!.isNotEmpty) {
      if (DateTime.tryParse(values['leave_until']!) == null) {
        _message(
          'Enter a valid expected return date in YYYY-MM-DD format',
          error: true,
        );
        return;
      }
      payload['leave_until'] = values['leave_until'];
    }
    if (values['study_status'] == 'short_term') {
      if (DateTime.tryParse(values['enrollment_start']!) == null ||
          DateTime.tryParse(values['enrollment_end']!) == null) {
        _message(
          'Enter valid enrolment dates in YYYY-MM-DD format',
          error: true,
        );
        return;
      }
      payload['enrollment_start'] = values['enrollment_start'];
      payload['enrollment_end'] = values['enrollment_end'];
    }
    final result = await context.read<UsersRepository>().update(student.id,
      payload,
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _message('Study status updated');
        _refresh();
      case Err(:final error):
        _message(error.toString(), error: true);
    }
  }

  Future<void> _requestOnlineBook(User student) async {
    final search = TextEditingController();
    var matches = <Book>[];
    Book? selected;
    var searching = false;
    var submitting = false;
    final result = await showDialog<Book?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Online book request · ${student.name}'),
          content: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: search,
                  decoration: InputDecoration(
                    labelText: 'Search digital books',
                    hintText: 'Title, author or book code',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: () async {
                        setDialogState(() {
                          searching = true;
                          selected = null;
                        });
                        final response = await context
                            .read<BooksRepository>()
                            .list(search: search.text.trim(), size: 20);
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          searching = false;
                          matches = response is Ok<Paginated<Book>>
                              ? response.data.items
                                    .where(
                                      (b) =>
                                          b.pdfUrl != null &&
                                          b.pdfUrl!.isNotEmpty,
                                    )
                                    .toList()
                              : [];
                        });
                      },
                    ),
                  ),
                  onSubmitted: (_) async {
                    setDialogState(() {
                      searching = true;
                      selected = null;
                    });
                    final response = await context.read<BooksRepository>().list(
                      search: search.text.trim(),
                      size: 20,
                    );
                    if (!dialogContext.mounted) return;
                    setDialogState(() {
                      searching = false;
                      matches = response is Ok<Paginated<Book>>
                          ? response.data.items
                                .where(
                                  (b) =>
                                      b.pdfUrl != null && b.pdfUrl!.isNotEmpty,
                                )
                                .toList()
                          : [];
                    });
                  },
                ),
                const SizedBox(height: 10),
                if (searching) const LinearProgressIndicator(),
                if (!searching && matches.isEmpty && search.text.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'No digital books found. Only books with an online file are listed.',
                    ),
                  ),
                if (matches.isNotEmpty) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Select a digital title'),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      itemBuilder: (_, i) {
                        final book = matches[i];
                        return ListTile(
                          dense: true,
                          selected: selected?.id == book.id,
                          title: Text(
                            book.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${book.author} · ${book.bookCode ?? 'No code'}',
                          ),
                          trailing: selected?.id == book.id
                              ? const Icon(
                                  Icons.check_circle,
                                  color: DiiColors.blue,
                                )
                              : null,
                          onTap: () => setDialogState(() => selected = book),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const Text(
                  'The request will be sent to the librarian for approval. Restricted files are not exposed to anonymous users.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected == null || submitting
                  ? null
                  : () async {
                      setDialogState(() => submitting = true);
                      final response = await context
                          .read<BorrowingsRepository>()
                          .requestForStudent(
                            studentNumber: student.studentNumber,
                            bookId: selected!.id,
                          );
                      if (!dialogContext.mounted) return;
                      if (response is Ok) {
                        Navigator.pop(dialogContext, selected);
                      } else {
                        setDialogState(() => submitting = false);
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text((response as Err).error.toString()),
                            backgroundColor: DiiColors.danger,
                          ),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit request'),
            ),
          ],
        ),
      ),
    );
    search.dispose();
    if (result != null && mounted) {
      _message(
        student.hasAccount
            ? 'Online request for "${result.title}" submitted for librarian approval'
            : 'Request submitted. Link a verified active login account before digital access can be approved.',
      );
    }
  }

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? DiiColors.danger : DiiColors.deep,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phone = DiiBreakpoints.isPhone(context);
    final canChangeStatus = context.watch<AuthState>().user?.isAdmin ?? false;
    final canManageAccounts = context.watch<AuthState>().user?.isStaff ?? false;
    return ResponsiveShell(
      currentRoute: '/students',
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(phone ? 14 : 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Student Directory',
                              style: GoogleFonts.interTight(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: DiiColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Manage university student records, study status and optional library accounts.',
                              style: TextStyle(color: DiiColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: _quickRegister,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Quick Register'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _search,
                    onSubmitted: (_) => _refresh(),
                    decoration: InputDecoration(
                      hintText: 'Search student ID, name or email',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: _refresh,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All Students'),
                        selected: _status == null,
                        onSelected: (_) => setState(() {
                          _status = null;
                          _load();
                        }),
                      ),
                      for (final entry in _statuses.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _status == entry.key,
                          onSelected: (_) => setState(() {
                            _status = entry.key;
                            _load();
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FutureBuilder<Result<Paginated<User>>>(
                    future: _future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting)
                        return const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      if (!snapshot.hasData)
                        return _error('Unable to load student directory.');
                      final result = snapshot.data!;
                      if (result is Err<Paginated<User>>)
                        return _error(result.error.toString());
                      final page = (result as Ok<Paginated<User>>).data;
                      if (page.items.isEmpty) return _empty();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${page.total} students',
                            style: const TextStyle(
                              color: DiiColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (phone)
                            ...page.items.map(
                              (student) =>
                                  _studentCard(student, canChangeStatus, canManageAccounts),
                            )
                          else
                            _desktopTable(page.items, canChangeStatus, canManageAccounts),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _desktopTable(
    List<User> students,
    bool canChangeStatus,
    bool canManageAccounts,
  ) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DiiColors.border),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(const Color(0xFFF6F8FB)),
        columns: const [
          DataColumn(label: Text('STUDENT')),
          DataColumn(label: Text('DEPARTMENT / YEAR')),
          DataColumn(label: Text('STUDY STATUS')),
          DataColumn(label: Text('LIBRARY ACCOUNT')),
          DataColumn(label: Text('TEMPORARY PASSWORD')),
          DataColumn(label: Text('ACTIONS')),
        ],
        rows: students
            .map(
              (s) => DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            s.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            s.studentNumber,
                            style: const TextStyle(
                              color: DiiColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    Text('${s.department ?? '—'} · Year ${s.year ?? '—'}'),
                  ),
                  DataCell(_statusPill(s)),
                  DataCell(_accountLabel(s)),
                  DataCell(canManageAccounts && s.hasAccount ? _passwordActions(s) : const Text('—')),
                  DataCell(
                    Wrap(
                      spacing: 4,
                      children: [
                        if (canChangeStatus)
                          TextButton.icon(
                            onPressed: () => _editStudent(s),
                            icon: const Icon(
                              Icons.edit_note_outlined,
                              size: 17,
                            ),
                            label: const Text('Edit'),
                          ),
                        if (!s.hasAccount && canChangeStatus)
                          TextButton.icon(
                            onPressed: () => _createLoginAccount(s),
                            icon: const Icon(Icons.person_add_alt_1, size: 17),
                            label: const Text('Create account'),
                          ),
                        TextButton.icon(
                          onPressed: () => _requestOnlineBook(s),
                          icon: const Icon(Icons.menu_book_outlined, size: 17),
                          label: const Text('Online request'),
                        ),
                        if (canChangeStatus)
                          TextButton.icon(
                            onPressed: () => _changeStatus(s),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Status'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    ),
  );

  Widget _studentCard(User s, bool canChangeStatus, bool canManageAccounts) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DiiColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.name,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 3),
        Text(
          s.studentNumber,
          style: const TextStyle(color: DiiColors.textSecondary),
        ),
        const SizedBox(height: 8),
        Text('${s.department ?? 'No department'} · Year ${s.year ?? '—'}'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [_statusPill(s), _accountLabel(s), if (canManageAccounts && s.hasAccount) _passwordActions(s)],
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 4,
          children: [
            if (canChangeStatus)
              TextButton.icon(
                onPressed: () => _editStudent(s),
                icon: const Icon(Icons.edit_note_outlined, size: 17),
                label: const Text('Edit'),
              ),
            if (!s.hasAccount && canChangeStatus)
              TextButton.icon(
                onPressed: () => _createLoginAccount(s),
                icon: const Icon(Icons.person_add_alt_1, size: 17),
                label: const Text('Create account'),
              ),
            TextButton.icon(
              onPressed: () => _requestOnlineBook(s),
              icon: const Icon(Icons.menu_book_outlined, size: 17),
              label: const Text('Online request'),
            ),
            if (canChangeStatus)
              TextButton.icon(
                onPressed: () => _changeStatus(s),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Status'),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _statusPill(User s) {
    final color = s.canBorrow ? DiiColors.blue : DiiColors.danger;
    final label = s.studyStatus == 'temporary_leave' && s.leaveBorrowingAllowed
        ? 'Temporary Leave · Exception'
        : s.studyStatus == 'graduated' && s.alumniBorrowingAllowed
        ? 'Graduated · Alumni access'
        : s.studyStatusLabel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _accountLabel(User s) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F4F8),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      s.hasAccount
          ? 'Login account · ${s.accountStatus ?? 'registered'}'
          : 'No login account',
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );

  Widget _empty() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(36),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DiiColors.border),
    ),
    child: const Column(
      children: [
        Icon(Icons.school_outlined, size: 36, color: DiiColors.textSecondary),
        SizedBox(height: 10),
        Text(
          'No students found',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          'Change your search or register a student.',
          style: TextStyle(color: DiiColors.textSecondary),
        ),
      ],
    ),
  );
  Widget _error(String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Text(text),
        TextButton(onPressed: _refresh, child: const Text('Retry')),
      ],
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
          : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    ),
  );

  String? _iso(DateTime? value) => value == null
      ? null
      : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
