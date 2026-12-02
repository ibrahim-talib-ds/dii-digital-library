import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/breakpoints.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/result.dart';
import '../../data/models/borrowing.dart';
import '../../data/repositories/borrowings_repository.dart';
import '../../state/auth_state.dart';
import '../layout/responsive_shell.dart';

/// All-time circulation history. Loan rows are updated in place as their
/// status changes, so a return never creates a second history entry.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.initialSearch});
  final String? initialSearch;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _searchController = TextEditingController();
  late Future<Ok<List<Borrowing>>?> _future;
  String _search = '';

  bool get _isStaff => context.read<AuthState>().user?.isStaff ?? false;

  @override
  void initState() {
    super.initState();
    _search = widget.initialSearch?.trim().toLowerCase() ?? '';
    _searchController.text = widget.initialSearch ?? '';
    _reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    final repo = context.read<BorrowingsRepository>();
    final request = _isStaff ? repo.listForStaff() : repo.mine();
    _future = request.then((r) => r is Ok<List<Borrowing>> ? r : null);
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = DiiBreakpoints.isPhone(context);
    final isStaff = context.watch<AuthState>().user?.isStaff ?? false;

    return ResponsiveShell(
      currentRoute: DiiRoutes.history,
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: DiiBreakpoints.pad(context),
                vertical: isPhone ? 14 : 24,
              ),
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
                              isStaff ? 'All-time circulation history' : 'My borrowing history',
                              style: GoogleFonts.interTight(
                                fontSize: isPhone ? 22 : 29,
                                fontWeight: FontWeight.w900,
                                color: DiiColors.textPrimary,
                                letterSpacing: -.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isStaff
                                  ? 'Every request, issue, overdue event and return — retained as a permanent loan record'
                                  : 'Your complete record of book requests, loans and returns',
                              style: const TextStyle(color: DiiColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh history',
                        onPressed: () => setState(_reload),
                        icon: const Icon(Icons.refresh_rounded, color: DiiColors.blue),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _search = value.trim().toLowerCase()),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: isStaff ? 'Search student number, student name or book' : 'Search your books',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: DiiColors.border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: DiiColors.border)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: _body(isStaff)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(bool isStaff) => FutureBuilder<Ok<List<Borrowing>>?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final result = snap.data;
          if (result == null) return _message('Could not load history. Check the connection and refresh.');

          final rows = result.data.where((b) {
            if (_search.isEmpty) return true;
            return (b.studentName ?? '').toLowerCase().contains(_search) ||
                (b.studentNumber ?? '').toLowerCase().contains(_search) ||
                (b.bookTitle ?? '').toLowerCase().contains(_search) ||
                (b.bookCode ?? '').toLowerCase().contains(_search);
          }).toList();

          if (rows.isEmpty) return _message(_search.isEmpty ? 'No borrowing records yet.' : 'No records match your search.');

          final overdueCount = rows.where((b) => b.isOverdue).length;
          final returnedCount = rows.where((b) => b.isReturned).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isStaff) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _countChip('ALL RECORDS', rows.length, DiiColors.blue),
                    _countChip('OVERDUE NOW', overdueCount, DiiColors.danger),
                    _countChip('RETURNED', returnedCount, DiiColors.green),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _recordCard(rows[index], isStaff),
                ),
              ),
            ],
          );
        },
      );

  Future<void> _deleteRecord(Borrowing b) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete history record?'),
        content: Text('This permanently removes the record for "${b.bookTitle ?? 'this book'}" and its related notifications. This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DiiColors.danger),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await context.read<BorrowingsRepository>().deleteRecord(b.id);
    if (!mounted) return;
    switch (result) {
      case Ok():
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('History record deleted')));
      case Err(:final error):
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Widget _recordCard(Borrowing b, bool isStaff) {
    final lateReturn = b.isReturned && b.dueAt != null && b.returnedAt != null && b.returnedAt!.isAfter(b.dueAt!);
    final status = b.isOverdue ? 'OVERDUE' : lateReturn ? 'RETURNED LATE' : b.isReturned ? 'RETURNED ON TIME' : b.status.label.toUpperCase();
    final color = b.isOverdue || lateReturn ? DiiColors.danger : b.isReturned ? DiiColors.green : DiiColors.blue;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: DiiColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 48,
                decoration: BoxDecoration(color: DiiColors.blue.withValues(alpha: .08), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.menu_book_rounded, color: DiiColors.blue),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.bookTitle ?? 'Book record', maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 14, color: DiiColors.textPrimary)),
                    if (b.bookCode != null) Text('Book code: ${b.bookCode}', style: const TextStyle(fontSize: 11, color: DiiColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(7)),
                child: Text(status, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: color)),
              ),
              if (isStaff && !b.isActive && !b.isOverdue)
                IconButton(
                  tooltip: 'Delete history record',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _deleteRecord(b),
                  icon: const Icon(Icons.delete_outline_rounded, size: 19, color: DiiColors.danger),
                ),
            ],
          ),
          if (isStaff) ...[
            const SizedBox(height: 9),
            InkWell(
              onTap: b.studentNumber == null ? null : () => context.go('${DiiRoutes.history}?search=${Uri.encodeQueryComponent(b.studentNumber!)}'),
              child: Row(
                children: [
                  const Icon(Icons.person_outline_rounded, size: 15, color: DiiColors.blue),
                  const SizedBox(width: 5),
                  Expanded(child: Text('${b.studentName ?? 'Unknown student'} · ${b.studentNumber ?? 'No student number'}', style: const TextStyle(color: DiiColors.blue, fontSize: 12, fontWeight: FontWeight.w700))),
                  const Icon(Icons.open_in_new_rounded, size: 13, color: DiiColors.textSecondary),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _dateDetail('Requested', b.requestedAt),
              if (b.approvedAt != null) _dateDetail('Issued', b.approvedAt!),
              if (b.dueAt != null) _dateDetail('Due', b.dueAt!),
              if (b.returnedAt != null) _dateDetail('Returned', b.returnedAt!),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dateDetail(String label, DateTime date) => Text('$label: ${_formatDate(date)}', style: const TextStyle(fontSize: 10, color: DiiColors.textSecondary));

  Widget _countChip(String label, int count, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(9)),
        child: Text('$label  $count', style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900)),
      );

  Widget _message(String text) => Center(child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: DiiColors.textSecondary)));

  String _formatDate(DateTime value) => '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
