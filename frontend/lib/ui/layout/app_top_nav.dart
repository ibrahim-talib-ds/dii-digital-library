import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../state/auth_state.dart';
import '../components/notification_bell.dart';
import '../components/user_avatar.dart';

class _NavLink {
  const _NavLink(this.label, this.route, this.icon);
  final String label;
  final String route;
  final IconData icon;
}

class AppTopNav extends StatelessWidget {
  const AppTopNav({super.key, required this.currentRoute});
  final String currentRoute;

  static const _library = <_NavLink>[
    _NavLink('Home', DiiRoutes.home, Icons.home_rounded),
    _NavLink('Browse Books', DiiRoutes.browse, Icons.menu_book_rounded),
    _NavLink('My Books', DiiRoutes.myBooks, Icons.book_rounded),
    _NavLink('History', DiiRoutes.history, Icons.history_rounded),
    _NavLink('Saved Books', '/saved', Icons.bookmark_outline_rounded),
    _NavLink('Messages', '/messages', Icons.chat_bubble_outline_rounded),
  ];

  static const _staff = <_NavLink>[
    _NavLink('Issue Book', '/issue-book', Icons.add_circle_outline_rounded),
    _NavLink('Borrow Requests', DiiRoutes.borrowRequests, Icons.inbox_rounded),
    _NavLink(
      'Receive Return',
      DiiRoutes.receiveReturn,
      Icons.assignment_return_rounded,
    ),
    _NavLink('Manage Books', DiiRoutes.manageBooks, Icons.edit_note_rounded),
    _NavLink('Student Directory', DiiRoutes.students, Icons.people_alt_rounded),
    _NavLink(
      'Login Accounts',
      DiiRoutes.manageUsers,
      Icons.manage_accounts_rounded,
    ),
  ];

  static const _admin = <_NavLink>[
    _NavLink('Librarians', DiiRoutes.manageLibrarians, Icons.badge_rounded),
    _NavLink('Reports', DiiRoutes.reports, Icons.bar_chart_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final user = auth.user;
    return Material(
      color: DiiColors.deep,
      elevation: 4,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 72,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 1120;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24),
                child: Row(
                  children: [
                    _brand(context, compact),
                    const SizedBox(width: 18),
                    if (!compact) ...[
                      Container(width: 1, height: 34, color: Colors.white24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final item in _library)
                                  _link(context, item),
                                if (user?.isStaff ?? false)
                                  _menu(
                                    context,
                                    'Staff Tools',
                                    Icons.work_outline_rounded,
                                    _staff,
                                  ),
                                if (user?.isAdmin ?? false)
                                  _menu(
                                    context,
                                    'Admin',
                                    Icons.shield_outlined,
                                    _admin,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      const Spacer(),
                      IconButton(
                        tooltip: 'Browse and search books',
                        onPressed: () => context.go(DiiRoutes.browse),
                        icon: const Icon(
                          Icons.search_rounded,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Open Library Assistant',
                        onPressed: () => context.go('/ai'),
                        icon: const Icon(
                          Icons.auto_awesome_rounded,
                          color: DiiColors.yellow,
                        ),
                      ),
                    ],
                    if (!compact) ...[
                      const SizedBox(width: 8),
                      _searchAction(context),
                      const SizedBox(width: 4),
                      _novaAction(context),
                    ],
                    const SizedBox(width: 4),
                    const NotificationBell(
                      iconColor: Colors.white,
                      iconSize: 22,
                    ),
                    const SizedBox(width: 4),
                    _accountMenu(
                      context,
                      user?.name ?? 'Guest',
                      user?.role.label ?? '',
                      user?.avatarUrl,
                    ),
                    if (compact) ...[
                      const SizedBox(width: 2),
                      IconButton(
                        tooltip: 'Open navigation',
                        onPressed: () => _openDrawer(
                          context,
                          user?.name ?? 'Guest',
                          user?.role.label ?? '',
                          user?.avatarUrl,
                          user?.isStaff ?? false,
                          user?.isAdmin ?? false,
                        ),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _brand(BuildContext context, bool compact) => InkWell(
    onTap: () => context.go(DiiRoutes.home),
    borderRadius: BorderRadius.circular(10),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Image.asset(
            'assets/images/digital_library.png',
            width: compact ? 42 : 48,
            height: 40,
            fit: BoxFit.contain,
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 9),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DII',
                style: GoogleFonts.interTight(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              Text(
                'Digital Library',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _link(BuildContext context, _NavLink item) {
    final active = currentRoute == item.route;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: () => context.go(item.route),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            color: active
                ? Colors.white.withValues(alpha: .12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border(
              bottom: BorderSide(
                color: active ? DiiColors.yellow : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: 20,
                color: active
                    ? DiiColors.yellow
                    : Colors.white.withValues(alpha: .9),
              ),
              const SizedBox(width: 6),
              Text(
                item.label,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(
    BuildContext context,
    String label,
    IconData icon,
    List<_NavLink> items,
  ) => PopupMenuButton<String>(
    tooltip: label,
    color: Colors.white,
    onSelected: (route) => context.go(route),
    itemBuilder: (_) => items
        .map(
          (e) => PopupMenuItem<String>(
            value: e.route,
            child: Row(
              children: [
                Icon(e.icon, size: 18, color: DiiColors.blue),
                const SizedBox(width: 10),
                Text(
                  e.label,
                  style: const TextStyle(
                    color: DiiColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        )
        .toList(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: Colors.white70,
          ),
        ],
      ),
    ),
  );

  Widget _searchAction(BuildContext context) => IconButton(
    tooltip: 'Search books',
    onPressed: () => context.go(DiiRoutes.browse),
    icon: const Icon(Icons.search_rounded, color: Colors.white),
  );

  Widget _novaAction(BuildContext context) => OutlinedButton.icon(
    onPressed: () => context.go('/ai'),
    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
    label: const Text('Library Assistant'),
    style: OutlinedButton.styleFrom(
      foregroundColor: DiiColors.yellow,
      side: BorderSide(color: DiiColors.yellow.withValues(alpha: .75)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );

  Widget _accountMenu(
    BuildContext context,
    String name,
    String role,
    String? avatar,
  ) => PopupMenuButton<String>(
    tooltip: 'Account options',
    color: Colors.white,
    onSelected: (value) async {
      if (value == 'profile') context.go(DiiRoutes.profile);
      if (value == 'signout') {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Sign out?'),
            content: const Text(
              'You will need to sign in again to access your library.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sign out'),
              ),
            ],
          ),
        );
        if (confirm == true && context.mounted) {
          await context.read<AuthState>().logout();
          if (context.mounted) context.go(DiiRoutes.login);
        }
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(
        value: 'profile',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.person_outline),
          title: Text('My Profile'),
        ),
      ),
      PopupMenuItem(
        value: 'signout',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.logout_rounded),
          title: Text('Sign Out'),
        ),
      ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          UserAvatar(
            name: name,
            imageUrl: avatar,
            size: 34,
            borderColor: DiiColors.yellow,
            borderWidth: 1.5,
          ),
          const SizedBox(width: 7),
          if (MediaQuery.sizeOf(context).width >= 1280)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.white70,
            size: 17,
          ),
        ],
      ),
    ),
  );

  void _openDrawer(
    BuildContext context,
    String name,
    String role,
    String? avatar,
    bool isStaff,
    bool isAdmin,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        decoration: const BoxDecoration(
          color: DiiColors.deep,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white38,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    UserAvatar(
                      name: name,
                      imageUrl: avatar,
                      size: 42,
                      borderColor: DiiColors.yellow,
                      borderWidth: 2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            role,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white24, height: 1),
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shrinkWrap: true,
                  children: [
                    for (final item in _library)
                      _drawerItem(sheetContext, item),
                    _drawerItem(
                      sheetContext,
                      const _NavLink(
                        'Library Assistant',
                        '/ai',
                        Icons.auto_awesome_rounded,
                      ),
                    ),
                    if (isStaff) ...[
                      const _DrawerHeading('STAFF TOOLS'),
                      for (final item in _staff)
                        _drawerItem(sheetContext, item),
                    ],
                    if (isAdmin) ...[
                      const _DrawerHeading('ADMINISTRATION'),
                      for (final item in _admin)
                        _drawerItem(sheetContext, item),
                    ],
                    _drawerItem(
                      sheetContext,
                      const _NavLink(
                        'Profile',
                        DiiRoutes.profile,
                        Icons.person_outline_rounded,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawerItem(BuildContext context, _NavLink item) => ListTile(
    dense: true,
    leading: Icon(
      item.icon,
      color: currentRoute == item.route ? DiiColors.yellow : Colors.white70,
    ),
    title: Text(
      item.label,
      style: GoogleFonts.inter(
        color: Colors.white,
        fontSize: 13,
        fontWeight: currentRoute == item.route
            ? FontWeight.w800
            : FontWeight.w600,
      ),
    ),
    selected: currentRoute == item.route,
    selectedTileColor: Colors.white.withValues(alpha: .1),
    onTap: () {
      Navigator.pop(context);
      context.go(item.route);
    },
  );
}

class _DrawerHeading extends StatelessWidget {
  const _DrawerHeading(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 5),
    child: Text(
      label,
      style: const TextStyle(
        color: DiiColors.yellow,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.2,
      ),
    ),
  );
}
