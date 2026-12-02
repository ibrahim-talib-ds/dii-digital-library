import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/breakpoints.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../data/models/enums.dart';
import '../../data/models/notification.dart';
import '../../state/auth_state.dart';
import '../../state/notifications_state.dart';
import '../layout/responsive_shell.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationsState>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = DiiBreakpoints.isPhone(context);
    final state = context.watch<NotificationsState>();

    return ResponsiveShell(
      currentRoute: DiiRoutes.notifications,
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Padding(
              padding: EdgeInsets.all(isPhone ? 16 : 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isPhone) ...[
                    Row(
                      children: [
                        Expanded(child: _pageTitle(state, true)),
                        IconButton(
                          tooltip: 'Refresh notifications',
                          onPressed: state.refresh,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: state.unread == 0 ? null : state.markAllRead,
                        child: const Text('Mark all read'),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(child: _pageTitle(state, false)),
                        TextButton(
                          onPressed: state.unread == 0
                              ? null
                              : state.markAllRead,
                          child: const Text('Mark all read'),
                        ),
                        IconButton(
                          tooltip: 'Refresh notifications',
                          onPressed: state.refresh,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  if (state.loading && state.items.isEmpty)
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (state.error != null && state.items.isEmpty)
                    Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: DiiColors.danger),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: state.refresh,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (state.items.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 54,
                              color: DiiColors.textSecondary,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'No notifications yet',
                              style: TextStyle(color: DiiColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          itemCount: state.items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = state.items[index];
                            return _NotificationTile(
                              item: item,
                              onTap: () => _open(item),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageTitle(NotificationsState state, bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Notifications',
          style: TextStyle(
            color: DiiColors.textPrimary,
            fontSize: compact ? 23 : 29,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          state.unread == 0
              ? 'You are all caught up'
              : '${state.unread} unread notifications',
          style: const TextStyle(color: DiiColors.textSecondary),
        ),
      ],
    );
  }

  Future<void> _open(AppNotification item) async {
    final state = context.read<NotificationsState>();
    if (!item.read) await state.markRead(item.id);
    if (!mounted) return;

    final role = context.read<AuthState>().user?.role;
    final isStaff = role == UserRole.librarian || role == UserRole.admin;

    if (item.relatedType == 'message' && item.relatedId != null) {
      context.go('/chat/${item.relatedId}');
      return;
    }

    switch (item.type) {
      case NotificationType.request:
        context.go(isStaff ? DiiRoutes.borrowRequests : DiiRoutes.myBooks);
      case NotificationType.approved:
      case NotificationType.returned:
      case NotificationType.overdue:
        context.go(isStaff ? DiiRoutes.receiveReturn : DiiRoutes.myBooks);
      case NotificationType.rejected:
        context.go(DiiRoutes.history);
      case NotificationType.info:
        context.go(DiiRoutes.home);
    }
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (item.type) {
      NotificationType.request => (Icons.inbox_rounded, DiiColors.yellow),
      NotificationType.approved => (Icons.check_circle_rounded, DiiColors.blue),
      NotificationType.rejected => (Icons.cancel_rounded, DiiColors.danger),
      NotificationType.returned => (
        Icons.assignment_turned_in_rounded,
        DiiColors.blue,
      ),
      NotificationType.overdue => (
        Icons.warning_amber_rounded,
        DiiColors.danger,
      ),
      NotificationType.info => (Icons.info_rounded, DiiColors.blue),
    };

    return ListTile(
      onTap: onTap,
      tileColor: item.read ? null : DiiColors.blue.withValues(alpha: 0.04),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        child: Icon(icon, color: color),
      ),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: DiiColors.textPrimary,
          fontWeight: item.read ? FontWeight.w600 : FontWeight.w800,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(item.body, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      trailing: item.read
          ? null
          : const Icon(Icons.circle, size: 9, color: DiiColors.danger),
    );
  }
}
