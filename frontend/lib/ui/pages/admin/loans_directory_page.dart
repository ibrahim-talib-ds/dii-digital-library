import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/breakpoints.dart';
import '../../../core/colors.dart';
import '../../../core/constants.dart';
import '../../../core/result.dart';
import '../../../data/models/borrowing.dart';
import '../../../data/repositories/borrowings_repository.dart';
import '../../layout/responsive_shell.dart';

class LoansDirectoryPage extends StatefulWidget {
  const LoansDirectoryPage({super.key, required this.status});
  final String status;

  @override
  State<LoansDirectoryPage> createState() => _LoansDirectoryPageState();
}

class _LoansDirectoryPageState extends State<LoansDirectoryPage> {
  late Future<Ok<List<Borrowing>>?> _future;
  final _searchController = TextEditingController();
  String _search = '';

  String get _title => switch (widget.status) {
    'returned' => 'Returned loans',
    'overdue' => 'Overdue loans',
    'rejected' => 'Rejected requests',
    'cancelled' => 'Cancelled requests',
    _ => 'Loan directory',
  };

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    _future = context
        .read<BorrowingsRepository>()
        .listForStaff(status: widget.status)
        .then((r) => r is Ok<List<Borrowing>> ? r : null);
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = DiiBreakpoints.isPhone(context);
    return ResponsiveShell(
      currentRoute: DiiRoutes.loanDirectory,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isPhone ? 14 : 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _title,
                          style: GoogleFonts.interTight(
                            fontSize: isPhone ? 23 : 29,
                            fontWeight: FontWeight.w900,
                            color: DiiColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(_reload),
                        tooltip: 'Refresh',
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: DiiColors.blue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) =>
                        setState(() => _search = value.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search student or book',
                    ),
                  ),
                  const SizedBox(height: 18),
                  FutureBuilder<Ok<List<Borrowing>>?>(
                    future: _future,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting)
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      final result = snap.data;
                      if (result == null)
                        return const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Could not load this loan list. Check the connection and refresh.',
                          ),
                        );
                      final items = result.data
                          .where(
                            (b) =>
                                _search.isEmpty ||
                                (b.studentName ?? '').toLowerCase().contains(
                                  _search,
                                ) ||
                                (b.studentNumber ?? '').toLowerCase().contains(
                                  _search,
                                ) ||
                                (b.bookTitle ?? '').toLowerCase().contains(
                                  _search,
                                ),
                          )
                          .toList();
                      if (items.isEmpty)
                        return const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Text('No matching records found.'),
                          ),
                        );
                      return Column(
                        children: [
                          for (final item in items) _loanCard(item, isPhone),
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

  Widget _loanCard(Borrowing b, bool isPhone) {
    final returned = b.status.name == 'returned';
    final statusColor = returned
        ? DiiColors.blue
        : (b.isOverdue ? DiiColors.danger : DiiColors.yellow);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.all(isPhone ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DiiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  b.bookTitle ?? 'Book record',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.interTight(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: DiiColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  b.isOverdue ? 'OVERDUE' : b.status.label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: b.studentNumber == null ? null : () => context.go('${DiiRoutes.history}?search=${Uri.encodeQueryComponent(b.studentNumber!)}'),
            child: Text(
              '${b.studentName ?? 'Unknown student'}  ·  ${b.studentNumber ?? '—'}  ·  View full history',
              style: const TextStyle(fontSize: 12, color: DiiColors.blue, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _detail('Requested', _date(b.requestedAt)),
              if (b.dueAt != null) _detail('Due', _date(b.dueAt!)),
              if (b.returnedAt != null)
                _detail('Returned', _date(b.returnedAt!)),
              if (b.bookCode != null) _detail('Book code', b.bookCode!),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detail(String label, String value) => Text(
    '$label: $value',
    style: const TextStyle(fontSize: 11, color: DiiColors.textSecondary),
  );

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
