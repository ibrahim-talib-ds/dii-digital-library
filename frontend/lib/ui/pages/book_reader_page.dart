import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../data/api/token_store.dart';

import '../../core/colors.dart';

class BookReaderPage extends StatelessWidget {
  const BookReaderPage({super.key, required this.title, required this.pdfUrl});

  final String title;
  final String pdfUrl;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(pdfUrl);
    final valid = uri != null && (uri.scheme == 'https');
    final token = context.read<TokenStore>().accessToken;
    final proxyUri = valid
        ? Uri.parse(
            ApiConfig.baseUrl,
          ).replace(path: '/books/proxy-pdf', queryParameters: {'url': pdfUrl})
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F8),
      appBar: AppBar(
        backgroundColor: DiiColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.interTight(
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                'IN-APP READER',
                style: TextStyle(
                  color: DiiColors.yellow,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ),
        ],
      ),
      body: !valid
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This book has an invalid PDF address. Please contact the librarian.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : PdfViewer.uri(
              proxyUri!,
              headers: {
                if (token != null && token.isNotEmpty)
                  'Authorization': 'Bearer $token',
              },
              preferRangeAccess: true,
              params: PdfViewerParams(
                backgroundColor: const Color(0xFFE8ECF2),
                errorBannerBuilder: (context, error, stackTrace, documentRef) =>
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 52,
                              color: DiiColors.blue,
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'This PDF could not be loaded',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              error.toString(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: DiiColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Check that the PDF link is public and points to a valid PDF file.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                textSelectionParams: const PdfTextSelectionParams(
                  enabled: true,
                ),
              ),
            ),
    );
  }
}
