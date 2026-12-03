import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/result.dart';
import '../../data/repositories/auth_repository.dart';
import '../../state/auth_state.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.role});

  final String? role; // 'student' | 'librarian'

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  bool get _isLibrarian => widget.role == 'librarian';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/university.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Image.asset(
              'assets/images/library.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: DiiColors.background),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 600;
                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 16 : 28,
                    vertical: compact ? 18 : 32,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - (compact ? 36 : 64),
                    ),
                    child: Center(
                      child: Container(
                        width: 520,
                        padding: EdgeInsets.all(compact ? 20 : 32),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: DiiColors.border),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 34,
                              offset: Offset(0, 16),
                            ),
                          ],
                        ),
                        child: _formArea(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── form area ───
  Widget _formArea() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A restrained university identity: logo, clear heading and plain language.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/digital_library.png',
              width: 48,
              height: 48,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DiiColors.blue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'DII',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DII DIGITAL LIBRARY',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: DiiColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Your university library',
                    style: TextStyle(
                      color: DiiColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Back',
              onPressed: () => context.go(DiiRoutes.splash),
              icon: const Icon(Icons.close_rounded),
              color: DiiColors.textSecondary,
            ),
          ],
        ),
        const SizedBox(height: 28),
        Container(
          width: 38,
          height: 3,
          decoration: BoxDecoration(
            color: DiiColors.yellow,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _isLibrarian ? 'Staff sign in' : 'Welcome back',
          style: GoogleFonts.interTight(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: DiiColors.textPrimary,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _isLibrarian ? 'Sign in with the staff account issued to you.' : 'Sign in with the student number and password registered with the library.',
          style: const TextStyle(
            color: DiiColors.textSecondary,
            fontSize: 13.5,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 24),

        // tabs
        Container(
          decoration: BoxDecoration(
            color: DiiColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DiiColors.border),
          ),
          padding: const EdgeInsets.all(4),
          child: TabBar(
            controller: _tabs,
            indicator: BoxDecoration(
              color: DiiColors.blue,
              borderRadius: BorderRadius.circular(9),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelColor: Colors.white,
            unselectedLabelColor: DiiColors.textSecondary,
            labelStyle: GoogleFonts.inter(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
            unselectedLabelStyle: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
            tabs: [
              const Tab(text: 'Sign in', height: 44),
              Tab(
                text: _isLibrarian ? 'Staff registration' : 'New student',
                height: 44,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        SizedBox(
          height: 440,
          child: TabBarView(
            controller: _tabs,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _LoginForm(isLibrarian: _isLibrarian),
              _isLibrarian
                  ? _SignupFlow(isLibrarian: true)
                  : const _StudentActivationNotice(),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudentActivationNotice extends StatelessWidget {
  const _StudentActivationNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: DiiColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DiiColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, size: 30, color: DiiColors.blue),
          SizedBox(height: 14),
          Text(
            'Need a library account?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 8),
          Text(
            'Visit the library desk with your university ID. Staff will check your details and help you activate your account.',
            style: TextStyle(
              color: DiiColors.textSecondary,
              height: 1.5,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'For your security, entering another student’s number cannot create or open an account.',
            style: TextStyle(
              color: DiiColors.textPrimary,
              height: 1.5,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// LOGIN form
// ═══════════════════════════════════════════════════════════════════
class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.isLibrarian});
  final bool isLibrarian;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _num = TextEditingController();
  final _pw = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _num.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthState>();
    auth.clearError();

    final n = _num.text.trim();
    final p = _pw.text;
    if (n.isEmpty || p.isEmpty) {
      _snack('Enter student number and password');
      return;
    }
    setState(() => _busy = true);
    final ok = await auth.login(studentNumber: n, password: p);
    if (!mounted) return;
    setState(() => _busy = false);

    if (ok) {
      final user = context.read<AuthState>().user;
      // warn if role mismatch (soft — allows)
      if (widget.isLibrarian && user != null && user.isStudent) {
        _snack('This is a student account. Redirecting to student home.');
      }
      context.go(DiiRoutes.home);
    } else {
      _snack(auth.error ?? 'Login failed');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(m), backgroundColor: DiiColors.danger));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _num,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: widget.isLibrarian ? 'Staff ID' : 'Student number',
            hintText: '240023001',
            prefixIcon: const Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _pw,
          obscureText: _obscure,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _submit,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.login_rounded, size: 18),
            label: const Text('Sign In'),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DiiColors.blue.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: DiiColors.blue.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: DiiColors.blue.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Need help signing in? Please ask at the library desk.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DiiColors.blue.withValues(alpha: 0.8),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SIGNUP — 3-step for students, direct for librarians
// ═══════════════════════════════════════════════════════════════════
enum _Step { number, confirm, password }

class _SignupFlow extends StatefulWidget {
  const _SignupFlow({required this.isLibrarian});
  final bool isLibrarian;

  @override
  State<_SignupFlow> createState() => _SignupFlowState();
}

class _SignupFlowState extends State<_SignupFlow> {
  final _num = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  _Step _step = _Step.number;
  Map<String, dynamic>? _roster;
  Timer? _lookupTimer;
  String? _lastLookupNumber;

  @override
  void dispose() {
    _lookupTimer?.cancel();
    _num.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  void _scheduleLookup(String value) {
    _lookupTimer?.cancel();
    _roster = null;
    _lastLookupNumber = null;
    final n = value.trim();
    if (!RegExp(r'^\d{6,12}$').hasMatch(n)) return;
    _lookupTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted && _step == _Step.number) _lookup();
    });
  }

  Future<void> _lookup() async {
    final n = _num.text.trim();
    if (_lastLookupNumber == n && _roster != null) return;
    if (!RegExp(r'^\d{6,12}$').hasMatch(n)) {
      _snack('Student number must be 6-12 digits');
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = context.read<AuthRepository>();
      final res = await repo
          .lookupRoster(n)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (_num.text.trim() != n) {
        setState(() => _busy = false);
        return;
      }
      setState(() => _busy = false);
      switch (res) {
        case Ok(:final data):
          if (data['has_account'] == true) {
            _snack('This number already has an account. Use Login tab.');
            return;
          }
          setState(() {
            _roster = data;
            _lastLookupNumber = n;
            _step = _Step.confirm;
          });
        case Err(:final error):
          _snack(error.toString());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('Error: $e');
    }
  }

  Future<void> _create() async {
    final p = _pw.text;
    final p2 = _pw2.text;
    if (p.length < 8) {
      _snack('Password must be at least 8 characters');
      return;
    }
    if (p != p2) {
      _snack('Passwords do not match');
      return;
    }

    setState(() => _busy = true);
    final auth = context.read<AuthState>();
    final ok = await auth.signup(studentNumber: _num.text.trim(), password: p);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      context.go(DiiRoutes.home);
    } else {
      _snack(auth.error ?? 'Signup failed');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(m), backgroundColor: DiiColors.danger));

  @override
  Widget build(BuildContext context) {
    if (widget.isLibrarian) return _librarianMessage();
    switch (_step) {
      case _Step.number:
        return _stepNumber();
      case _Step.confirm:
        return _stepConfirm();
      case _Step.password:
        return _stepPassword();
    }
  }

  Widget _librarianMessage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Create Librarian Account',
          style: GoogleFonts.interTight(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: DiiColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Approved staff can register with an invitation code from the administrator.',
          style: TextStyle(
            fontSize: 12.5,
            color: DiiColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        _librarianForm(),
      ],
    );
  }

  Widget _librarianForm() {
    final staffNum = TextEditingController();
    final name = TextEditingController();
    final dept = TextEditingController();
    final invite = TextEditingController();
    final p1 = TextEditingController();
    final p2 = TextEditingController();
    bool obscure = true;
    bool busy = false;

    return StatefulBuilder(
      builder: (context, setInner) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: staffNum,
            decoration: const InputDecoration(
              labelText: 'Staff ID',
              hintText: 'LIB001',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: dept,
            decoration: const InputDecoration(
              labelText: 'Department (optional)',
              prefixIcon: Icon(Icons.school_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: invite,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Staff invitation code',
              prefixIcon: Icon(Icons.vpn_key_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: p1,
            obscureText: obscure,
            decoration: InputDecoration(
              labelText: 'Password (min 8)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setInner(() => obscure = !obscure),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: p2,
            obscureText: obscure,
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: Icon(Icons.lock_outline_rounded),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: busy
                  ? null
                  : () async {
                      final sn = staffNum.text.trim();
                      final nm = name.text.trim();
                      final pw = p1.text;
                      final pw2 = p2.text;
                      final inviteCode = invite.text.trim();
                      if (sn.length < 4) {
                        _snack('Staff ID must be at least 4 characters');
                        return;
                      }
                      if (nm.length < 2) {
                        _snack('Enter your full name');
                        return;
                      }
                      if (inviteCode.isEmpty) {
                        _snack('Enter the staff invitation code');
                        return;
                      }
                      if (pw.length < 8) {
                        _snack('Password must be at least 8 characters');
                        return;
                      }
                      if (pw != pw2) {
                        _snack('Passwords do not match');
                        return;
                      }

                      setInner(() => busy = true);
                      final auth = context.read<AuthState>();
                      final repo = context.read<AuthRepository>();
                      final res = await repo.librarianSignup(
                        staffNumber: sn,
                        name: nm,
                        password: pw,
                        inviteCode: inviteCode,
                        department: dept.text.trim().isEmpty
                            ? null
                            : dept.text.trim(),
                      );
                      if (!mounted) return;
                      setInner(() => busy = false);

                      switch (res) {
                        case Ok(:final data):
                          auth.updateUser(data);
                          // ignore: use_build_context_synchronously
                          context.go(DiiRoutes.home);
                        case Err(:final error):
                          _snack(error.toString());
                      }
                    },
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.person_add_rounded, size: 18),
              label: const Text('Create Librarian Account'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepNumber() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Look up your account',
          style: GoogleFonts.interTight(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: DiiColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Enter your student number — we will find your details.',
          style: TextStyle(
            fontSize: 12.5,
            color: DiiColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _num,
          keyboardType: TextInputType.number,
          onChanged: _scheduleLookup,
          onSubmitted: (_) => _lookup(),
          decoration: const InputDecoration(
            labelText: 'Student number',
            hintText: '240023001',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _lookup,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.search_rounded, size: 18),
            label: const Text('Look Up My Account'),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DiiColors.blue.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: DiiColors.blue.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: DiiColors.blue.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'If your number is not found, ask the librarian to register you.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DiiColors.blue.withValues(alpha: 0.85),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepConfirm() {
    final r = _roster!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Confirm your details',
          style: GoogleFonts.interTight(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: DiiColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'We found your record. Please confirm below.',
          style: TextStyle(fontSize: 12.5, color: DiiColors.textSecondary),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: DiiColors.blue.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DiiColors.blue.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: DiiColors.blue,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child:
                        (r['photo_url'] is String &&
                            (r['photo_url'] as String).isNotEmpty)
                        ? ClipOval(
                            child: Image.network(
                              r['photo_url'] as String,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  _initials(r['name'] as String),
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Text(
                            _initials(r['name'] as String),
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r['name'] as String,
                          style: GoogleFonts.interTight(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: DiiColors.textPrimary,
                          ),
                        ),
                        Text(
                          r['student_number'] as String,
                          style: const TextStyle(
                            fontSize: 12,
                            color: DiiColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(
                height: 1,
                color: DiiColors.border.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              _row(Icons.email_outlined, 'Email', r['email'] as String),
              const SizedBox(height: 8),
              _row(
                Icons.school_outlined,
                'Department',
                (r['department'] ?? '—') as String,
              ),
              const SizedBox(height: 8),
              _row(
                Icons.menu_book_outlined,
                'Course',
                (r['course'] ?? '—') as String,
              ),
              const SizedBox(height: 8),
              _row(
                Icons.timeline_rounded,
                'Year',
                r['year'] == null ? '—' : 'Year ${r['year']}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: () => setState(() => _step = _Step.password),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Yes, this is me'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: () => setState(() {
              _step = _Step.number;
              _roster = null;
            }),
            child: const Text('Not me — try again'),
          ),
        ),
      ],
    );
  }

  Widget _stepPassword() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Set your password',
          style: GoogleFonts.interTight(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: DiiColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'For ${_roster!['email']}',
          style: const TextStyle(
            fontSize: 12.5,
            color: DiiColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _pw,
          obscureText: _obscure,
          decoration: InputDecoration(
            labelText: 'Password (min 8)',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pw2,
          obscureText: _obscure,
          onSubmitted: (_) => _create(),
          decoration: const InputDecoration(
            labelText: 'Confirm password',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _create,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.person_add_rounded, size: 18),
            label: const Text('Create Account'),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: TextButton.icon(
            onPressed: () => setState(() => _step = _Step.confirm),
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: const Text('Back'),
          ),
        ),
      ],
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: DiiColors.blue),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label.toUpperCase(),
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: DiiColors.textSecondary,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: DiiColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  String _initials(String name) {
    final p = name.trim().split(RegExp(r'\s+'));
    if (p.isEmpty || p.first.isEmpty) return '?';
    if (p.length == 1) return p.first[0].toUpperCase();
    return (p.first[0] + p.last[0]).toUpperCase();
  }
}
