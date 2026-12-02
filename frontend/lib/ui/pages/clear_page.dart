import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../state/auth_state.dart';

class ClearPage extends StatefulWidget {
  const ClearPage({super.key});

  @override
  State<ClearPage> createState() => _ClearPageState();
}

class _ClearPageState extends State<ClearPage> {
  String _status = 'Clearing session…';

  @override
  void initState() {
    super.initState();
    _clear();
  }

  Future<void> _clear() async {
    await context.read<AuthState>().logout();
    if (!mounted) return;
    setState(() => _status = 'Session cleared.');
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    context.go(DiiRoutes.splash);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DiiColors.blue,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: DiiColors.yellow),
            const SizedBox(height: 20),
            Text(
              _status,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
