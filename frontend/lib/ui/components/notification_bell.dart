import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../state/notifications_state.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({
    super.key,
    this.iconColor = Colors.white,
    this.iconSize = 22,
  });

  final Color iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NotificationsState>();
    final count = state.unread;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: Icon(
            count > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded,
            color: iconColor,
            size: iconSize,
          ),
          tooltip: 'Notifications',
          onPressed: () async {
            await context.read<NotificationsState>().refresh();
            if (context.mounted) context.go(DiiRoutes.notifications);
          },
        ),
        if (count > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(minWidth: 18),
                decoration: BoxDecoration(
                  color: DiiColors.danger,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
