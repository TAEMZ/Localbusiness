import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/user/details_page.dart';

/// AppBar notifications bell with live unread badge.
/// Supports both regular user/owner inboxes and the Admin `admin_alerts` feed.
class NotificationsBellButton extends StatelessWidget {
  final bool isAdmin;

  const NotificationsBellButton({super.key, this.isAdmin = false});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null && !isAdmin) {
      return IconButton(
        tooltip: 'Notifications',
        icon: const Icon(Icons.notifications_outlined),
        onPressed: () => NotificationsSheet.show(context),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final stream = isAdmin
        ? FirebaseFirestore.instance
            .collection('admin_alerts')
            .where('read', isEqualTo: false)
            .limit(25)
            .snapshots()
        : FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('notifications')
            .where('read', isEqualTo: false)
            .limit(25)
            .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        final unread = snapshot.data?.docs.length ?? 0;
        return IconButton(
          tooltip:
              unread > 0 ? '$unread unread notifications' : 'Notifications',
          onPressed: () => NotificationsSheet.show(context, isAdmin: isAdmin),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor:
                isAdmin ? scheme.error : AppColors.accentOf(context),
            textColor: Colors.white,
            label: Text(
              unread > 9 ? '9+' : '$unread',
              style:
                  const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
            ),
            child: Icon(
              Icons.notifications_outlined,
              color: scheme.onSurface,
            ),
          ),
        );
      },
    );
  }
}

class NotificationsSheet {
  NotificationsSheet._();

  static void show(BuildContext context, {bool isAdmin = false}) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: scheme.surface,
      builder: (_) => _NotificationsSheetBody(isAdmin: isAdmin),
    );
  }
}

class _NotificationsSheetBody extends StatelessWidget {
  final bool isAdmin;

  const _NotificationsSheetBody({required this.isAdmin});

  DateTime? _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  Future<void> _markAllRead(String? uid) async {
    final col = isAdmin
        ? FirebaseFirestore.instance.collection('admin_alerts')
        : FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('notifications');
    final snap = await col.where('read', isEqualTo: false).get();
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    if (snap.docs.isNotEmpty) await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.outline,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
            child: Row(
              children: [
                Text(
                  isAdmin ? 'Moderation Alerts' : 'Notifications',
                  style: AppTypography.display(ctx, size: 22),
                ),
                const Spacer(),
                if (isAdmin || uid != null)
                  TextButton(
                    onPressed: () => _markAllRead(uid),
                    child: const Text('Mark all read'),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outline),
          Expanded(
            child: isAdmin
                ? _buildAdminAlerts(ctx, scrollController)
                : _buildUserNotifications(ctx, scrollController, uid),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminAlerts(
    BuildContext context,
    ScrollController scrollController,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('admin_alerts')
          .orderBy('createdAt', descending: true)
          .limit(40)
          .snapshots(),
      builder: (ctx, snap) {
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 40,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No moderation alerts',
                    style: AppTypography.display(ctx, size: 19),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'New flags, reports, auto-suspensions, and verification requests appear here.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            20 + MediaQuery.of(ctx).viewPadding.bottom,
          ),
          itemCount: docs.length,
          separatorBuilder: (_, __) => Divider(
            height: 1,
            color: scheme.outline.withValues(alpha: 0.65),
          ),
          itemBuilder: (ctx, i) {
            final doc = docs[i];
            final item = doc.data() as Map<String, dynamic>;
            final unread = item['read'] == false;
            final type = (item['type'] ?? '').toString();
            final ts = _parseDate(item['createdAt']);
            final icon = switch (type) {
              'auto_suspend' => Icons.block_rounded,
              'verification_request' => Icons.verified_user_outlined,
              'flag_review' => Icons.chat_bubble_outline_rounded,
              _ => Icons.outlined_flag_rounded,
            };
            final iconColor = type == 'auto_suspend'
                ? scheme.error
                : (unread
                    ? AppColors.accentOf(ctx)
                    : scheme.onSurfaceVariant);

            return InkWell(
              onTap: () {
                if (unread) doc.reference.update({'read': true});
                Navigator.pop(ctx);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(icon, size: 19, color: iconColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (item['title'] ?? 'Alert').toString(),
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (item['body'] ?? '').toString(),
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          if (ts != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('MMM d · h:mm a').format(ts),
                              style: AppTypography.numeric(
                                ctx,
                                size: 10.5,
                                weight: FontWeight.w500,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUserNotifications(
    BuildContext context,
    ScrollController scrollController,
    String? uid,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<QuerySnapshot>(
      stream: uid != null
          ? FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('notifications')
              .orderBy('createdAt', descending: true)
              .limit(25)
              .snapshots()
          : null,
      builder: (ctx, inboxSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('announcements')
              .orderBy('createdAt', descending: true)
              .limit(20)
              .snapshots(),
          builder: (ctx, annSnap) {
            final items = <Map<String, dynamic>>[];

            for (final doc in inboxSnap.data?.docs ?? const []) {
              final d = doc.data() as Map<String, dynamic>;
              items.add({
                ...d,
                'id': doc.id,
                'ref': doc.reference,
                'isPersonal': true,
              });
            }
            for (final doc in annSnap.data?.docs ?? const []) {
              final d = doc.data() as Map<String, dynamic>;
              if (uid != null && d['creatorId']?.toString() == uid) continue;
              items.add({
                ...d,
                'id': doc.id,
                'isPersonal': false,
                'read': true,
              });
            }

            items.sort((a, b) {
              final ta = _parseDate(a['createdAt']);
              final tb = _parseDate(b['createdAt']);
              if (ta == null && tb == null) return 0;
              if (ta == null) return 1;
              if (tb == null) return -1;
              return tb.compareTo(ta);
            });

            if (items.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 42,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'You are all caught up',
                        style: AppTypography.display(ctx, size: 19),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'New reviews, owner replies, offers, and local listings appear here.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                6,
                20,
                20 + MediaQuery.of(ctx).viewPadding.bottom,
              ),
              itemCount: items.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: scheme.outline.withValues(alpha: 0.65),
              ),
              itemBuilder: (ctx, i) {
                final item = items[i];
                final unread = item['read'] == false;
                final type = (item['type'] ?? '').toString();
                final ts = _parseDate(item['createdAt']);
                final businessId = (item['businessId'] ?? '').toString();
                final creatorId = (item['creatorId'] ?? '').toString();

                final icon = switch (type) {
                  'new_review' => Icons.chat_bubble_outline_rounded,
                  'owner_reply' => Icons.reply_rounded,
                  'new_offer' => Icons.local_offer_outlined,
                  _ => Icons.storefront_outlined,
                };

                return InkWell(
                  onTap: () {
                    if (item['isPersonal'] == true && unread) {
                      (item['ref'] as DocumentReference?)
                          ?.update({'read': true});
                    }
                    Navigator.pop(ctx);
                    if (businessId.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(
                            businessId: businessId,
                            creatorId: creatorId,
                          ),
                        ),
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            icon,
                            size: 19,
                            color: unread
                                ? AppColors.accentOf(ctx)
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (item['title'] ?? 'Notification').toString(),
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: unread
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                (item['body'] ?? '').toString(),
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                              if (ts != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  DateFormat('MMM d · h:mm a').format(ts),
                                  style: AppTypography.numeric(
                                    ctx,
                                    size: 10.5,
                                    weight: FontWeight.w500,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
