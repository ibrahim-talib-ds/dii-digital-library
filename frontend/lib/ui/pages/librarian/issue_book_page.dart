import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/breakpoints.dart';
import '../../../core/colors.dart';
import '../../../core/result.dart';
import '../../../data/models/book.dart';
import '../../../data/models/student.dart';
import '../../../data/repositories/books_repository.dart';
import '../../../data/repositories/borrowings_repository.dart';
import '../../../data/repositories/users_repository.dart';
import '../../layout/responsive_shell.dart';

class IssueBookPage extends StatefulWidget {
  const IssueBookPage({super.key});

  @override
  State<IssueBookPage> createState() => _IssueBookPageState();
}

class _IssueBookPageState extends State<IssueBookPage> {
  // student
  final _studentCtl = TextEditingController();
  Student? _student;
  List<Student> _studentSuggestions = [];
  Timer? _studentDebounce;
  bool _studentTyping = false;
  String? _studentError;

  // book
  final _bookCtl = TextEditingController();
  Book? _book;
  List<Book> _bookSuggestions = [];
  Timer? _bookDebounce;
  bool _bookTyping = false;
  String? _bookError;

  // issue
  final _daysCtl = TextEditingController(text: '14');
  bool _issuing = false;

  @override
  void dispose() {
    _studentDebounce?.cancel();
    _studentCtl.dispose();
    _bookDebounce?.cancel();
    _bookCtl.dispose();
    _daysCtl.dispose();
    super.dispose();
  }

  // ── lookup student by number ──
  Future<void> _liveSearchStudent(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _studentSuggestions = [];
        _studentTyping = false;
      });
      return;
    }
    setState(() => _studentTyping = true);

    final repo = context.read<UsersRepository>();
    final res = await repo.listStudents(search: q, size: 8);

    if (!mounted) return;
    switch (res) {
      case Ok(:final data):
        setState(() {
          _studentSuggestions = data.items
              .where((student) => student.canBorrow)
              .toList();
          _studentTyping = false;
          _studentError = _studentSuggestions.isEmpty
              ? 'No currently eligible students found. Check the Study Status or enrolment dates.'
              : null;
        });
      case Err():
        setState(() {
          _studentSuggestions = [];
          _studentTyping = false;
        });
    }
  }

  void _selectStudent(Student u) {
    setState(() {
      _student = u;
      _studentCtl.text = '${u.studentNumber} — ${u.name}';
      _studentSuggestions = [];
      _studentError = null;
    });
    FocusScope.of(context).unfocus();
  }

  // ── lookup book by code ──
  Future<void> _liveSearchBook(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _bookSuggestions = [];
        _bookTyping = false;
      });
      return;
    }
    setState(() => _bookTyping = true);

    final repo = context.read<BooksRepository>();
    final res = await repo.list(search: q, size: 8);

    if (!mounted) return;
    switch (res) {
      case Ok(:final data):
        setState(() {
          _bookSuggestions = data.items;
          _bookTyping = false;
        });
      case Err():
        setState(() {
          _bookSuggestions = [];
          _bookTyping = false;
        });
    }
  }

  void _selectBook(Book b) {
    setState(() {
      _book = b;
      _bookCtl.text = '${b.bookCode ?? ""} — ${b.title}';
      _bookSuggestions = [];
      _bookError = null;
    });
    FocusScope.of(context).unfocus();
  }

  // ── issue ──
  Future<void> _issue() async {
    if (_student == null || _book == null) return;
    final days = int.tryParse(_daysCtl.text.trim()) ?? 14;
    if (days < 1 || days > 90) {
      _snack('Days must be between 1 and 90', DiiColors.danger);
      return;
    }

    setState(() => _issuing = true);
    final repo = context.read<BorrowingsRepository>();
    final res = await repo.issue(
      studentNumber: _student!.studentNumber,
      bookCode: _book!.bookCode ?? '',
      days: days,
    );
    if (!mounted) return;
    setState(() => _issuing = false);

    switch (res) {
      case Ok():
        _snack('Issued "${_book!.title}" to ${_student!.name}', DiiColors.blue);
        setState(() {
          _student = null;
          _book = null;
          _studentCtl.clear();
          _bookCtl.clear();
          _studentSuggestions = [];
          _bookSuggestions = [];
          _daysCtl.text = '14';
        });
      case Err(:final error):
        _snack(error.toString(), DiiColors.danger);
    }
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = DiiBreakpoints.isPhone(context);
    return ResponsiveShell(
      currentRoute: '/issue-book',
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isPhone ? 14 : 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(),
                  const SizedBox(height: 20),
                  _card1(),
                  const SizedBox(height: 16),
                  _card2(),
                  const SizedBox(height: 16),
                  _card3(),
                  const SizedBox(height: 24),
                  _actions(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Issue Book',
          style: GoogleFonts.interTight(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: DiiColors.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Issue a physical book to a student at the counter',
          style: TextStyle(color: DiiColors.textSecondary, fontSize: 13),
        ),
      ],
    );
  }

  Widget _card1() {
    return _card(
      step: '1',
      title: 'Find Student',
      icon: Icons.person_search_rounded,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _studentCtl,
            onChanged: (val) {
              if (_studentDebounce?.isActive ?? false)
                _studentDebounce!.cancel();
              _studentDebounce = Timer(const Duration(milliseconds: 300), () {
                _liveSearchStudent(val);
              });
            },
            decoration: InputDecoration(
              labelText: 'Search by student number or name',
              hintText: 'e.g. 240023015 or Muhammadjon',
              prefixIcon: const Icon(Icons.search_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: _studentTyping
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          if (_studentSuggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DiiColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  for (final u in _studentSuggestions)
                    InkWell(
                      onTap: () => _selectStudent(u),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                color: DiiColors.blue,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initials(u.name),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.name,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${u.studentNumber} · ${u.department ?? ""} · Year ${u.year ?? ""}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: DiiColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: DiiColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (_studentError != null) ...[
            const SizedBox(height: 10),
            _errorBox(_studentError!),
          ],
          if (_student != null) ...[
            const SizedBox(height: 12),
            _studentTile(_student!),
          ],
        ],
      ),
    );
  }

  Widget _card2() {
    return _card(
      step: '2',
      title: 'Find Book',
      icon: Icons.menu_book_rounded,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _bookCtl,
            onChanged: (val) {
              if (_bookDebounce?.isActive ?? false) _bookDebounce!.cancel();
              _bookDebounce = Timer(const Duration(milliseconds: 300), () {
                _liveSearchBook(val);
              });
            },
            decoration: InputDecoration(
              labelText: 'Search by title, author, code, or ISBN',
              hintText: 'e.g. CS-001, Clean Code, Robert Martin, 978...',
              prefixIcon: const Icon(Icons.search_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: _bookTyping
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          if (_bookSuggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DiiColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  for (final b in _bookSuggestions)
                    InkWell(
                      onTap: () => _selectBook(b),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 46,
                              decoration: BoxDecoration(
                                color: DiiColors.blue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.menu_book_rounded,
                                color: DiiColors.yellow,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${b.bookCode ?? ""} · ${b.author} · ${b.availableCopies}/${b.totalCopies} copies',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: DiiColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: DiiColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (_bookError != null) ...[
            const SizedBox(height: 10),
            _errorBox(_bookError!),
          ],
          if (_book != null) ...[const SizedBox(height: 12), _bookTile(_book!)],
        ],
      ),
    );
  }

  Widget _card3() {
    return _card(
      step: '3',
      title: 'Loan Details',
      icon: Icons.calendar_today_rounded,
      body: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _daysCtl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Loan duration (days)',
                helperText: 'Min 1 · Max 90',
                prefixIcon: Icon(Icons.timelapse_rounded),
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final ready = _student != null && _book != null && !_issuing;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        OutlinedButton.icon(
          onPressed: _issuing
              ? null
              : () => setState(() {
                  _student = null;
                  _book = null;
                  _studentCtl.clear();
                  _bookCtl.clear();
                  _studentError = null;
                  _bookError = null;
                  _daysCtl.text = '14';
                }),
          icon: const Icon(Icons.clear_rounded, size: 18),
          label: const Text('Reset'),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: ready ? _issue : null,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 28),
            ),
            icon: _issuing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_rounded, size: 18),
            label: Text(_issuing ? 'Issuing…' : 'Issue Book'),
          ),
        ),
      ],
    );
  }

  // ─── helpers ───
  Widget _card({
    required String step,
    required String title,
    required IconData icon,
    required Widget body,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DiiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: DiiColors.blue,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  step,
                  style: GoogleFonts.interTight(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, size: 18, color: DiiColors.blue),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.interTight(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: DiiColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }

  Widget _studentTile(Student u) {
    final initials = _initials(u.name);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DiiColors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DiiColors.blue.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: DiiColors.blue,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.name,
                  style: GoogleFonts.interTight(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: DiiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${u.studentNumber} · ${u.department ?? "—"} · Year ${u.year ?? "—"}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: DiiColors.textSecondary,
                  ),
                ),
                Text(
                  u.hasAccount
                      ? 'Login account registered'
                      : 'No login account required for counter borrowing',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: DiiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.check_circle_rounded,
            color: DiiColors.blue,
            size: 22,
          ),
        ],
      ),
    );
  }

  Widget _bookTile(Book b) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DiiColors.yellow.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DiiColors.yellow.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 60,
            decoration: BoxDecoration(
              color: DiiColors.blue,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.menu_book_rounded,
              color: DiiColors.yellow,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.interTight(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: DiiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Code: ${b.bookCode} · Author: ${b.author}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: DiiColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${b.availableCopies} / ${b.totalCopies} copies available',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: b.availableCopies > 0
                        ? DiiColors.blue
                        : DiiColors.danger,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBox(String msg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DiiColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: DiiColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: DiiColors.danger,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(fontSize: 12.5, color: DiiColors.danger),
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final p = name.trim().split(RegExp(r'\s+'));
    if (p.isEmpty) return '?';
    if (p.length == 1) return p.first[0].toUpperCase();
    return (p.first[0] + p.last[0]).toUpperCase();
  }
}
