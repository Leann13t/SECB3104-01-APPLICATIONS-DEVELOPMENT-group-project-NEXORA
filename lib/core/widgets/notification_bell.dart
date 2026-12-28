import 'package:flutter/material.dart';

import '../../viewmodels/app_data.dart';
import '../../viewmodels/contribution_inbox.dart';
import '../theme/app_colors.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.child, this.onProfile});
  final Widget child;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final inbox = AppScope.of(context).discoveries.notices;
    return ListenableBuilder(
      listenable: inbox,
      builder: (context, _) {
        final count = inbox.enabled ? inbox.unreadCount : 0;
        return Semantics(
          label: 'Notifications, $count unread',
          button: true,
          child: GestureDetector(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              showDragHandle: true,
              backgroundColor: AppColors.background,
              builder: (ctx) => _InboxSheet(inbox: inbox, onProfile: onProfile),
            ),
            child: Badge.count(
              count: count,
              isLabelVisible: count > 0,
              backgroundColor: const Color(0xffb4483a),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _InboxSheet extends StatelessWidget {
  const _InboxSheet({required this.inbox, required this.onProfile});
  final ContributionInbox inbox;
  final VoidCallback? onProfile;
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .72,
        child: ListenableBuilder(
          listenable: inbox,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Notifications',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (inbox.unreadCount > 0)
                      TextButton(
                        onPressed: () => inbox.markRead(),
                        child: const Text('Mark all read'),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: inbox.items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            inbox.signedIn
                                ? 'Your submissions and review results will appear here.'
                                : 'Sign in to see updates about your posts.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: inbox.items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = inbox.items[index];
                          final unread = inbox.unread(item);
                          final (icon, color) = switch (item.kind) {
                            NoticeKind.approved => (
                              Icons.check_circle_outline,
                              AppColors.primaryDark,
                            ),
                            NoticeKind.submitted => (
                              Icons.outbox_outlined,
                              AppColors.darkBrown,
                            ),
                            NoticeKind.rejected => (
                              Icons.edit_outlined,
                              const Color(0xffb4483a),
                            ),
                          };
                          final date = item.date?.toLocal();
                          return Material(
                            color: unread
                                ? AppColors.lightMint
                                : Colors.transparent,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              leading: Icon(icon, color: color),
                              title: Text(
                                item.title,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: unread
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.post.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(item.message),
                                  if (date != null)
                                    Text(
                                      MaterialLocalizations.of(context)
                                          .formatMediumDate(date),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.secondaryText,
                                      ),
                                    ),
                                ],
                              ),
                              trailing: unread
                                  ? const Icon(
                                      Icons.circle,
                                      size: 10,
                                      color: AppColors.primaryDark,
                                    )
                                  : null,
                              onTap: () => inbox.markRead(item),
                            ),
                          );
                        },
                      ),
              ),
              if (inbox.signedIn && onProfile != null)
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    onProfile!();
                  },
                  icon: const Icon(Icons.person_outline),
                  label: const Text('View my contributions'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
