import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/breakpoints.dart';
import '../../../core/colors.dart';
import '../../../core/constants.dart';
import '../../../core/result.dart';
import '../../../data/models/book.dart';
import '../../../data/models/category.dart';
import '../../../data/models/paginated.dart';
import '../../../data/repositories/books_repository.dart';
import '../../../data/repositories/categories_repository.dart';
import '../../layout/responsive_shell.dart';
import '../../components/barcode_scanner_dialog.dart';

class ManageBooksPage extends StatefulWidget {
  const ManageBooksPage({super.key});

  @override
  State<ManageBooksPage> createState() => _ManageBooksPageState();
}

class _ManageBooksPageState extends State<ManageBooksPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String? _categoryFilter;
  late Future<Ok<Paginated<Book>>?> _future;
  List<Category> _categories = const [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final res = await context.read<CategoriesRepository>().list();
    if (!mounted) return;
    if (res is Ok<List<Category>>) {
      setState(() => _categories = res.data);
    }
  }

  void _reload() {
    _future = context
        .read<BooksRepository>()
        .list(
          search: _search.isEmpty ? null : _search,
          categoryId: _categoryFilter,
          size: 100,
        )
        .then((r) => r is Ok<Paginated<Book>> ? r : null);
  }

  Future<void> _openEditor({Book? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BookEditorDialog(
        existing: existing,
        categories: _categories,
      ),
    );
    if (saved == true) setState(_reload);
  }

  Future<void> _delete(Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: DiiColors.danger,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_outline_rounded,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            const Text('Delete Book?'),
          ],
        ),
        content: Text(
          'Soft-delete "${book.title}" from the catalog? '
          'Borrow history stays intact.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: DiiColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_rounded, size: 16),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final res = await context.read<BooksRepository>().delete(book.id);
    if (!mounted) return;
    switch (res) {
      case Ok():
        _snack('Deleted "${book.title}"', DiiColors.blue);
        setState(_reload);
      case Err(:final error):
        _snack(error.toString(), DiiColors.danger);
    }
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color),
    );
  }


  @override
  Widget build(BuildContext context) {
    final isPhone = DiiBreakpoints.isPhone(context);

    return ResponsiveShell(
      currentRoute: DiiRoutes.manageBooks,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isPhone ? 14 : 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1300),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _pageHeader(isPhone),
                  const SizedBox(height: 20),
                  _toolbar(isPhone),
                  const SizedBox(height: 16),
                  _body(isPhone),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── header ───
  Widget _pageHeader(bool isPhone) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Manage Books',
                style: GoogleFonts.interTight(
                  fontSize: isPhone ? 22 : 28,
                  fontWeight: FontWeight.w900,
                  color: DiiColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text('Home',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: DiiColors.blue,
                        fontWeight: FontWeight.w600,
                      )),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.chevron_right_rounded,
                        size: 14, color: DiiColors.textSecondary),
                  ),
                  Text('Books Catalog',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: DiiColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      )),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => setState(_reload),
          icon: const Icon(Icons.refresh_rounded),
          color: DiiColors.blue,
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  // ─── toolbar: search + add ───
  Widget _toolbar(bool isPhone) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DiiColors.border),
      ),
      child: isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _searchField(),
                const SizedBox(height: 10),
                _addButton(),
              ],
            )
          : Row(
              children: [
                Expanded(child: _searchField()),
                const SizedBox(width: 12),
                _addButton(),
              ],
            ),
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() {
        _search = v.trim();
        _reload();
      }),
      decoration: InputDecoration(
        hintText: 'Search books by title, author, or code',
        prefixIcon: const Icon(Icons.search_rounded, color: DiiColors.blue),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {
                    _search = '';
                    _reload();
                  });
                },
              ),
      ),
    );
  }

  Widget _addButton() {
    return ElevatedButton.icon(
      onPressed: () => _openEditor(),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: const Text('Add Book'),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
    );
  }

  // ─── body ───
  Widget _body(bool isPhone) {
    return FutureBuilder<Ok<Paginated<Book>>?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(60),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final ok = snap.data;
        if (ok == null) return _error();
        if (ok.data.items.isEmpty) return _empty();

        return Column(
          children: [
            // counter strip
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: DiiColors.blue.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DiiColors.blue.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: DiiColors.blue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.menu_book_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${ok.data.total} ${ok.data.total == 1 ? "book" : "books"} in catalog',
                    style: GoogleFonts.interTight(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: DiiColors.blue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ─── classic table ───
            if (!isPhone) _desktopTable(ok.data.items)
            else Column(
              children: [
                for (final b in ok.data.items) ...[
                  _mobileCard(b),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  // ─── desktop table ───
  Widget _desktopTable(List<Book> books) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DiiColors.border),
      ),
      child: Column(
        children: [
          // table header
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: DiiColors.blue.withValues(alpha: 0.04),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(
                bottom: BorderSide(color: DiiColors.border),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 60), // cover space
                const SizedBox(width: 14),
                Expanded(
                  flex: 4,
                  child: Text('BOOK',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: DiiColors.textSecondary,
                        letterSpacing: 1.2,
                      )),
                ),
                Expanded(
                  flex: 2,
                  child: Text('CATEGORY',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: DiiColors.textSecondary,
                        letterSpacing: 1.2,
                      )),
                ),
                Expanded(
                  flex: 2,
                  child: Text('COPIES',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: DiiColors.textSecondary,
                        letterSpacing: 1.2,
                      )),
                ),
                SizedBox(
                  width: 100,
                  child: Text('ACTIONS',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: DiiColors.textSecondary,
                        letterSpacing: 1.2,
                      )),
                ),
              ],
            ),
          ),
          // rows
          for (var i = 0; i < books.length; i++) ...[
            _desktopRow(books[i]),
            if (i < books.length - 1)
              Divider(
                height: 1,
                color: DiiColors.border.withValues(alpha: 0.6),
              ),
          ],
        ],
      ),
    );
  }

  Widget _desktopRow(Book b) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _cover(b, 60, 90),
          const SizedBox(width: 14),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.interTight(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: DiiColors.textPrimary,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  b.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: DiiColors.textSecondary,
                  ),
                ),
                if (b.bookCode != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: DiiColors.blue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      b.bookCode!,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: DiiColors.blue,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: DiiColors.yellow.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: DiiColors.yellow.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                b.categoryName ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: DiiColors.blue,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: _copiesPill(b),
          ),
          SizedBox(
            width: 100,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _iconAction(
                  Icons.edit_outlined,
                  DiiColors.blue,
                  'Edit',
                  () => _openEditor(existing: b),
                ),
                const SizedBox(width: 4),
                _iconAction(
                  Icons.delete_outline_rounded,
                  DiiColors.danger,
                  'Delete',
                  () => _delete(b),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _copiesPill(Book b) {
    final out = b.isOut;
    final low = b.isLowStock;
    final color = out
        ? DiiColors.danger
        : low
            ? DiiColors.yellow
            : DiiColors.blue;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                out
                    ? Icons.block_rounded
                    : Icons.check_circle_rounded,
                size: 12,
                color: out ? DiiColors.danger : DiiColors.blue,
              ),
              const SizedBox(width: 5),
              Text(
                '${b.availableCopies} / ${b.totalCopies}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: out ? DiiColors.danger : DiiColors.blue,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _iconAction(
    IconData icon,
    Color color,
    String tooltip,
    VoidCallback onTap,
  ) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }

  // ─── mobile card ───
  Widget _mobileCard(Book b) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DiiColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cover(b, 56, 84),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: DiiColors.textPrimary,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(b.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: DiiColors.textSecondary,
                    )),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (b.bookCode != null)
                      _chip(b.bookCode!, DiiColors.blue),
                    if (b.categoryName != null)
                      _chip(b.categoryName!, DiiColors.yellow),
                    _chip('${b.availableCopies}/${b.totalCopies}',
                        DiiColors.blue),
                  ],
                ),
              ],
            ),
          ),
          Column(
            children: [
              _iconAction(Icons.edit_outlined, DiiColors.blue, 'Edit',
                  () => _openEditor(existing: b)),
              const SizedBox(height: 6),
              _iconAction(Icons.delete_outline_rounded, DiiColors.danger,
                  'Delete', () => _delete(b)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, Color bg) {
    final isYellow = bg == DiiColors.yellow;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: isYellow ? 1 : 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: DiiColors.blue,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  // ─── cover ───
  Widget _cover(Book b, double w, double h) {
    return SizedBox(
      width: w, height: h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: b.coverUrl != null && b.coverUrl!.isNotEmpty
            ? Image.network(
                b.coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _coverFallback(),
              )
            : _coverFallback(),
      ),
    );
  }

  Widget _coverFallback() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [DiiColors.blue, DiiColors.deep],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Icon(Icons.menu_book_rounded,
            color: DiiColors.yellow, size: 22),
      );

  Widget _empty() => Container(
        padding: const EdgeInsets.all(60),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                color: DiiColors.blue.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.menu_book_outlined,
                  size: 50, color: DiiColors.blue.withValues(alpha: 0.4)),
            ),
            const SizedBox(height: 20),
            Text('No books yet',
                style: GoogleFonts.interTight(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: DiiColors.blue,
                )),
            const SizedBox(height: 6),
            const Text('Add your first book to get started',
                style: TextStyle(color: DiiColors.textSecondary)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add First Book'),
            ),
          ],
        ),
      );

  Widget _error() => Container(
        padding: const EdgeInsets.all(60),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 64, color: DiiColors.textDisabled),
            const SizedBox(height: 12),
            const Text('Could not load books'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => setState(_reload),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
}

// ═══════════════════════════════════════════════════════════════════
// Editor dialog — Add / Edit book
// ═══════════════════════════════════════════════════════════════════
class _BookEditorDialog extends StatefulWidget {
  const _BookEditorDialog({this.existing, required this.categories});
  final Book? existing;
  final List<Category> categories;

  @override
  State<_BookEditorDialog> createState() => _BookEditorDialogState();
}

class _BookEditorDialogState extends State<_BookEditorDialog> {
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _code = TextEditingController();
  final _isbn = TextEditingController();
  final _copyBarcodeCtl = TextEditingController();
  Book? _scannedCopyBook;
  bool _scanningCopy = false;
  String? _copyScanError;


  Future<String?> _scanBarcode(TextEditingController controller) async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => const BarcodeScannerDialog(),
    );
    if (result != null) {
      controller.text = result;
      setState(() {});
      return result;
    }
    return null;
  }


  Future<void> _lookupCopy(String code) async {
    if (code.trim().isEmpty) return;
    setState(() {
      _scanningCopy = true;
      _copyScanError = null;
      _scannedCopyBook = null;
    });
    
    final repo = context.read<BooksRepository>();
    final res = await repo.lookupCopy(code.trim());
    
    if (!mounted) return;
    setState(() => _scanningCopy = false);
    
    switch (res) {
      case Ok(:final data):
        setState(() {
          _scannedCopyBook = data;
          
          // ─── AUTO-FILL THE FORM FIELDS ───
          _title.text = data.title;
          _author.text = data.author;
          _isbn.text = data.isbn ?? '';
          _pages.text = data.pages?.toString() ?? '';
          _cover.text = data.coverUrl ?? '';
          _pdf.text = data.pdfUrl ?? '';
          _desc.text = data.description ?? '';
          
          // Auto-fill book code and category too
          if (data.bookCode != null && data.bookCode!.isNotEmpty) {
            _code.text = data.bookCode!;
          }
          
          // The Book model in Flutter should have categoryId, 
          // If it causes an error, we will remove this line.
          if (data.categoryId != null) {
             _categoryId = data.categoryId;
          }
        });
      case Err(:final error):
        setState(() => _copyScanError = error.toString());
    }
  }

  Future<void> _lookupIsbn(String isbn) async {
    if (isbn.trim().isEmpty) return;
    
        
    try {
      final repo = context.read<BooksRepository>();
      final res = await repo.lookupIsbn(isbn.trim());
      
      if (!mounted) return;
            
      switch (res) {
        case Ok(:final data):
          setState(() {
            if (data['title'] != null) _title.text = data['title'];
            if (data['author'] != null) _author.text = data['author'];
            if (data['pages'] != null) _pages.text = data['pages'].toString();
            if (data['cover_url'] != null) _cover.text = data['cover_url'];
            if (data['description'] != null) _desc.text = data['description'];
          });
          _snack('Book found: ${data['title']}');
        case Err(:final error):
          _snack('Could not fetch: ${error}');
      }
    } catch (e) {
      if (!mounted) return;
            _snack('Error: $e');
    }
  }
  
  // live-updates the barcode preview
  final _previewTick = ValueNotifier<int>(0);
  final _cover = TextEditingController();
  final _pdf = TextEditingController();
  final _pages = TextEditingController();
  final _total = TextEditingController(text: '1');
  final _desc = TextEditingController();

  String? _categoryId;
  bool _saving = false;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _title.text = e.title;
      _author.text = e.author;
      _code.text = e.bookCode ?? '';
      _isbn.text = e.isbn ?? '';
      _cover.text = e.coverUrl ?? '';
      _pdf.text = e.pdfUrl ?? '';
      _pages.text = e.pages?.toString() ?? '';
      _total.text = e.totalCopies.toString();
      _desc.text = e.description ?? '';
      _categoryId = e.categoryId;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _code.dispose();
    _isbn.dispose();
    _copyBarcodeCtl.dispose();
    _previewTick.dispose();
    _cover.dispose();
    _pdf.dispose();
    _pages.dispose();
    _total.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _author.text.trim().isEmpty) {
      _snack('Title and author are required');
      return;
    }

    setState(() => _saving = true);

    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'author': _author.text.trim(),
      'book_code': _code.text.trim().isEmpty ? null : _code.text.trim(),
      'isbn': _isbn.text.trim().isEmpty ? null : _isbn.text.trim(),
      'cover_url': _cover.text.trim().isEmpty ? null : _cover.text.trim(),
      'pdf_url': _pdf.text.trim().isEmpty ? null : _pdf.text.trim(),
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'pages': int.tryParse(_pages.text.trim()),
      'total_copies': int.tryParse(_total.text.trim()) ?? 1,
      'category_id': _categoryId,
    };

    final repo = context.read<BooksRepository>();
    final res = _isNew
        ? await repo.create(body)
        : await repo.update(widget.existing!.id, body);

    if (!mounted) return;
    switch (res) {
      case Ok():
        Navigator.pop(context, true);
      case Err(:final error):
        setState(() => _saving = false);
        _snack(error.toString());
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: DiiColors.danger),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ─── Header (Blue Brand) ───
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: DiiColors.blue,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: DiiColors.yellow,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.add_rounded, color: DiiColors.blue, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add New Book', style: GoogleFonts.interTight(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text('Scan the book barcode or ISBN to get details automatically', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // ─── Body ───
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 900;

                    final leftColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Step 1: Scan Book Info (Tabs)
                        _sectionLabel('1. SCAN BOOK INFORMATION'),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: DiiColors.blue,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 16),
                                    const SizedBox(width: 8),
                                    Text('Scan from Book', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: DiiColors.border),
                                ),
                                child: Center(
                                  child: Text('Manual Entry', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: DiiColors.textSecondary)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Scanning Cards (as requested by your prompt)
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: DiiColors.border)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.qr_code_scanner_rounded, size: 20, color: DiiColors.blue),
                                        const SizedBox(width: 8),
                                        Text('Scan Book Barcode', style: GoogleFonts.interTight(fontWeight: FontWeight.w900, fontSize: 13, color: DiiColors.textPrimary)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text('Connect USB scanner and scan here:', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: DiiColors.textSecondary)),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _copyBarcodeCtl,
                                      autofocus: true,
                                      onSubmitted: _lookupCopy,
                                      decoration: InputDecoration(
                                        hintText: 'e.g. CS-001-01',
                                        prefixIcon: _scanningCopy 
                                            ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                                            : const Icon(Icons.usb_rounded, size: 18),
                                        border: const OutlineInputBorder(),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                      ),
                                    ),
                                    if (_copyScanError != null) ...[
                                      const SizedBox(height: 8),
                                      Text(_copyScanError!, style: const TextStyle(color: DiiColors.danger, fontSize: 10, fontWeight: FontWeight.bold)),
                                    ],
                                    if (_scannedCopyBook != null) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.green)),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(_scannedCopyBook!.title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green)),
                                            Text('Author: ${_scannedCopyBook!.author}', style: const TextStyle(fontSize: 10, color: Colors.green)),
                                            Text('Status: Available', style: const TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: DiiColors.border)),
                                child: Column(
                                  children: [
                                    const Icon(Icons.qr_code_2_rounded, size: 32, color: DiiColors.blue),
                                    const SizedBox(height: 8),
                                    Text('Scan ISBN', style: GoogleFonts.interTight(fontWeight: FontWeight.w900, fontSize: 13, color: DiiColors.textPrimary)),
                                    const SizedBox(height: 4),
                                    Text('Scan ISBN to auto-fill details.', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: DiiColors.textSecondary)),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 34, width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          final code = await _scanBarcode(_isbn);
                                          if (code != null) await _lookupIsbn(code);
                                        },
                                        icon: const Icon(Icons.camera_alt_rounded, size: 14),
                                        label: const Text('Start ISBN Scanner', style: TextStyle(fontSize: 11)),
                                        style: OutlinedButton.styleFrom(foregroundColor: DiiColors.blue, side: const BorderSide(color: DiiColors.blue)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        _sectionLabel('2. BOOK DETAILS (Auto-filled from ISBN)'),
                        const SizedBox(height: 10),

                        // Cover + Title/Author
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 90, height: 130,
                              decoration: BoxDecoration(color: DiiColors.blue.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(8), border: Border.all(color: DiiColors.border)),
                              clipBehavior: Clip.antiAlias,
                              child: _cover.text.isNotEmpty
                                  ? Image.network(_cover.text, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_rounded, color: DiiColors.blue, size: 40))
                                  : const Icon(Icons.menu_book_rounded, color: DiiColors.blue, size: 40),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: [
                                  _field(_title, 'Title *', Icons.title_rounded),
                                  _field(_author, 'Author *', Icons.person_outline_rounded),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _field(_isbn, 'ISBN', Icons.qr_code_rounded,
                                suffix: IconButton(
                                  icon: const Icon(Icons.qr_code_scanner_rounded, color: DiiColors.blue),
                                  onPressed: () async {
                                    final code = await _scanBarcode(_isbn);
                                    if (code != null) await _lookupIsbn(code);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: _field(_pages, 'Pages', Icons.description_outlined, numeric: true)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _field(_code, 'Book Code *', Icons.tag_rounded,
                                suffix: IconButton(
                                  icon: const Icon(Icons.qr_code_scanner_rounded, color: DiiColors.blue),
                                  onPressed: () => _scanBarcode(_code),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue: _categoryId,
                                decoration: const InputDecoration(labelText: 'Category', prefixIcon: Icon(Icons.category_outlined)),
                                items: [
                                  const DropdownMenuItem<String?>(value: null, child: Text('— Select —')),
                                  ...widget.categories.map((c) => DropdownMenuItem<String?>(value: c.id, child: Text(c.name))),
                                ],
                                onChanged: (v) => setState(() => _categoryId = v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _field(_cover, 'Cover URL', Icons.image_outlined),
                        const SizedBox(height: 12),
                        _field(_pdf, 'PDF URL', Icons.picture_as_pdf_outlined),

                        const SizedBox(height: 20),
                        _sectionLabel('3. COPY & BARCODE (Library Specific)'),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Row(
                                children: [
                                  Expanded(child: _field(_total, 'Total Copies *', Icons.copy_rounded, numeric: true)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: DiiColors.border), borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 40, width: 120,
                                    child: CustomPaint(painter: _BarcodePainter(_code.text.isEmpty ? 'CS-001-01' : '${_code.text}-01')),
                                  ),
                                  Text(_code.text.isEmpty ? 'CS-001-01' : '${_code.text}-01', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    );

                    final rightColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: DiiColors.blue.withValues(alpha: 0.02), borderRadius: BorderRadius.circular(12), border: Border.all(color: DiiColors.border)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.info_outline_rounded, size: 16, color: DiiColors.blue),
                                  const SizedBox(width: 6),
                                  Text('How It Works?', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: DiiColors.blue)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _infoStep('1', 'Scan ISBN', 'Get book details (title, author, cover).', Icons.qr_code_scanner_rounded),
                              _infoStep('2', 'System Check', 'System checks if book exists.', Icons.search_rounded),
                              _infoStep('3', 'Generate Barcode', 'A unique library barcode is created.', Icons.qr_code_2_rounded),
                              _infoStep('4', 'Save & Print', 'Save the book and print the label.', Icons.print_rounded),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _sectionLabel('BARCODE PREVIEW'),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: const Color(0xFFFFF7DB), borderRadius: BorderRadius.circular(12), border: Border.all(color: DiiColors.yellow.withValues(alpha: 0.7))),
                          child: Column(
                            children: [
                              Text('DII LIBRARY', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: DiiColors.blue)),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 60,
                                child: CustomPaint(
                                  painter: _BarcodePainter(_code.text.isEmpty ? 'CS-001-01' : '${_code.text}-01'),
                                  size: const Size(double.infinity, 60),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _code.text.isEmpty ? 'CS-001-01' : '${_code.text}-01',
                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: DiiColors.blue, letterSpacing: 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: leftColumn),
                          const SizedBox(width: 24),
                          Expanded(flex: 4, child: rightColumn),
                        ],
                      );
                    } else {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          leftColumn,
                          const SizedBox(height: 24),
                          rightColumn,
                        ],
                      );
                    }
                  },
                ),
              ),
            ),
    // ─── actions ───
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: DiiColors.background,
                borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(18)),
                border: Border(
                  top: BorderSide(color: DiiColors.border),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: Text(_isNew ? 'Create Book' : 'Save Changes'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Row(
      children: [
        Container(
          width: 3, height: 14,
          decoration: BoxDecoration(
            color: DiiColors.yellow,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            color: DiiColors.blue,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }


  Widget _infoStep(String num, String title, String subtitle, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24, height: 24,
            decoration: const BoxDecoration(color: DiiColors.blue, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(num, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 10.5, color: DiiColors.textSecondary, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController ctl, String label, IconData icon,
      {bool numeric = false, Widget? suffix}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctl,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: suffix,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// Live barcode preview — shows generated copy codes CS-001-01 …
// ═══════════════════════════════════════════════════════════════


class _BarcodePainter extends CustomPainter {
  _BarcodePainter(this.code);
  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black;
    // deterministic: use character codes of the string
    final bytes = code.codeUnits;
    int x = 2;
    int i = 0;
    while (x < size.width - 2) {
      final c = bytes[i % bytes.length];
      final wide = (c + i) % 3 == 0;
      final w = wide ? 3.0 : 1.5;
      canvas.drawRect(
        Rect.fromLTWH(x.toDouble(), 0, w, size.height - 10),
        paint,
      );
      final gap = 1.5 + ((c + i) % 3).toDouble();
      x += (w + gap).ceil();
      i++;
      if (i > 200) break;
    }
    final line = Paint()
      ..color = Colors.black
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 6),
      Offset(size.width, size.height - 6),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter old) => old.code != code;
}
