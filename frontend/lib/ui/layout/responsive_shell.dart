import 'package:flutter/material.dart';

import '../../core/colors.dart';
import 'app_sidebar.dart';
import 'app_bottom_nav.dart';
import 'app_top_nav.dart';

/// Shared responsive frame: a floating top bar, persistent desktop sidebar,
/// and a flexible content area. Small screens use the top bar's navigation
/// role-aware bottom navigation instead of squeezing a sidebar beside the page.
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({
    super.key,
    required this.currentRoute,
    required this.child,
  });

  final String currentRoute;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 1120
          ? AppBottomNav(currentRoute: currentRoute)
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final showSidebar = width >= 1120;
            final horizontalInset = width < 600 ? 10.0 : 20.0;
            final topInset = width < 600 ? 8.0 : 14.0;

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalInset,
                    topInset,
                    horizontalInset,
                    width < 600 ? 8 : 14,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: DiiColors.deep,
                      borderRadius: BorderRadius.circular(width < 600 ? 14 : 18),
                      boxShadow: [
                        BoxShadow(
                          color: DiiColors.deep.withValues(alpha: 0.18),
                          blurRadius: 22,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(width < 600 ? 14 : 18),
                      child: AppTopNav(currentRoute: currentRoute),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalInset,
                      0,
                      horizontalInset,
                      width < 600 ? 8 : 16,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showSidebar) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: AppSidebar(
                              currentRoute: currentRoute,
                            ),
                          ),
                          SizedBox(width: width < 1120 ? 12 : 18),
                        ],
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: ColoredBox(
                              color: const Color(0xFFF7F9FC),
                              child: child,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
