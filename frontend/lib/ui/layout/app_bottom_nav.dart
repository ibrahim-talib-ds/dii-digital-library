import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../state/auth_state.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentRoute});

  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user;
    final isAdmin = user?.isAdmin ?? false;
    final isStaff = user?.isStaff ?? false;
    final items = isAdmin
        ? <_Tab>[
            _Tab('Home', Icons.home_rounded, DiiRoutes.home),
            _Tab('Student Directory', Icons.people_alt_rounded, DiiRoutes.students),
            _Tab('History', Icons.history_rounded, DiiRoutes.history),
            _Tab('Reports', Icons.bar_chart_rounded, DiiRoutes.reports),
            _Tab('Profile', Icons.person_rounded, DiiRoutes.profile),
          ]
        : isStaff
            ? <_Tab>[
                _Tab('Home', Icons.home_rounded, DiiRoutes.home),
                _Tab('Student Directory', Icons.people_alt_rounded, DiiRoutes.students),
                _Tab('Issue', Icons.add_circle_outline_rounded, '/issue-book'),
                _Tab('History', Icons.history_rounded, DiiRoutes.history),
                _Tab('Profile', Icons.person_rounded, DiiRoutes.profile),
              ]
            : <_Tab>[
                _Tab('Home', Icons.home_rounded, DiiRoutes.home),
                _Tab('Browse', Icons.library_books_rounded, DiiRoutes.browse),
                _Tab('My Books', Icons.book_rounded, DiiRoutes.myBooks),
                _Tab('History', Icons.history_rounded, DiiRoutes.history),
                _Tab('Profile', Icons.person_rounded, DiiRoutes.profile),
              ];

    final index = items.indexWhere((t) => t.route == currentRoute);
    final safeIndex = index < 0 ? 0 : index;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DiiColors.border)),
        boxShadow: [
          BoxShadow(
            color: DiiColors.deep.withValues(alpha: .07),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavDestination(
                    tab: items[i],
                    selected: i == safeIndex,
                    onTap: () => context.go(items[i].route),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavDestination extends StatelessWidget {
  const _NavDestination({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? DiiColors.blue.withValues(alpha: .10) : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  tab.icon,
                  size: 21,
                  color: selected ? DiiColors.blue : DiiColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? DiiColors.blue : DiiColors.textSecondary,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
}

class _Tab {
  const _Tab(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}
