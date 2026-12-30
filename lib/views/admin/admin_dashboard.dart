import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/admin/admin_services.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/notifications_sheet.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late final Future<bool> _isAdminFuture;

  @override
  void initState() {
    super.initState();
    _isAdminFuture = AdminService.isAdmin();
    _isAdminFuture.then((isAdmin) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (isAdmin && uid != null) {
        NotificationService.startListening(uid, isAdmin: true);
      }
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await Sonner.confirm(
      context,
      title: 'Sign Out',
      message: 'End your administrator session on this device?',
      confirmLabel: 'Sign Out',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    NotificationService.stopListening();
    Provider.of<BusinessProvider>(context, listen: false).clearSessionData();
    await AdminService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/welcome_page', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);

    return FutureBuilder<bool>(
      future: _isAdminFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(strokeWidth: 2.5, color: accent),
                  const SizedBox(height: 16),
                  Text(
                    'Verifying administrator access...',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError || snapshot.data != true) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 46,
                          color: scheme.error,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Administrator Access Required',
                          textAlign: TextAlign.center,
                          style: AppTypography.display(context, size: 22),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your account does not have permission to view moderation controls.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/welcome_page',
                              (_) => false,
                            ),
                            child: const Text('Return to Welcome'),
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

        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              titleSpacing: 16,
              title: Row(
                children: [
                  const BrandMark(size: 26),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Moderation',
                        style: AppTypography.display(context, size: 20),
                      ),
                      Text(
                        'Administrator Operations',
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                const NotificationsBellButton(isAdmin: true),
                IconButton(
                  tooltip: 'Sign out',
                  icon: Icon(
                    Icons.logout_rounded,
                    color: scheme.onSurfaceVariant,
                    size: 21,
                  ),
                  onPressed: _confirmLogout,
                ),
                const SizedBox(width: 6),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(124),
                child: Column(
                  children: [
                    Divider(height: 1, color: scheme.outline),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: _AdminSummaryRow(),
                    ),
                    TabBar(
                      indicatorColor: accent,
                      indicatorWeight: 2.5,
                      labelColor: scheme.onSurface,
                      unselectedLabelColor: scheme.onSurfaceVariant,
                      dividerColor: scheme.outline,
                      labelPadding: EdgeInsets.zero,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                      tabs: const [
                        Tab(
                          height: 48,
                          icon: Icon(Icons.storefront_outlined, size: 18),
                          text: 'Listings',
                        ),
                        Tab(
                          height: 48,
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 17,
                          ),
                          text: 'Reviews',
                        ),
                        Tab(
                          height: 48,
                          icon: Icon(Icons.manage_accounts_outlined, size: 19),
                          text: 'Accounts',
                        ),
                        Tab(
                          height: 48,
                          icon: Icon(Icons.history_rounded, size: 18),
                          text: 'Audit',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            body: const TabBarView(
              children: [
                _FlaggedBusinesses(),
                _FlaggedReviews(),
                _FlaggedUsers(),
                _AuditLogView(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdminSummaryRow extends StatelessWidget {
  const _AdminSummaryRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SummaryMetricTile(
            label: 'Listings',
            icon: Icons.storefront_outlined,
            stream: AdminService.getFlaggedBusinesses(),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _SummaryMetricTile(
            label: 'Reviews',
            icon: Icons.chat_bubble_outline_rounded,
            stream: AdminService.getFlaggedReviews(),
          ),
        ),
        const SizedBox(width: 6),
        const Expanded(
          child: _AccountsSummaryMetricTile(),
        ),
      ],
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Stream<QuerySnapshot> stream;

  const _SummaryMetricTile({
    required this.label,
    required this.icon,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        final hasQueue = count > 0;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outline),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 14,
                color: hasQueue ? scheme.error : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snapshot.hasData ? '$count' : '—',
                      style: AppTypography.numeric(
                        context,
                        size: 14,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 9.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AccountsSummaryMetricTile extends StatelessWidget {
  const _AccountsSummaryMetricTile();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<QuerySnapshot>(
      stream: AdminService.getFlaggedUsers(),
      builder: (context, flaggedSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: AdminService.getSuspendedUsers(),
          builder: (context, suspendedSnap) {
            final ids = <String>{
              ...?flaggedSnap.data?.docs.map((d) => d.id),
              ...?suspendedSnap.data?.docs.map((d) => d.id),
            };
            final ready = flaggedSnap.hasData || suspendedSnap.hasData;
            final hasQueue = ids.isNotEmpty;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scheme.outline),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.manage_accounts_outlined,
                    size: 14,
                    color: hasQueue ? scheme.error : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ready ? '${ids.length}' : '—',
                          style: AppTypography.numeric(
                            context,
                            size: 14,
                            color: scheme.onSurface,
                          ),
                        ),
                        Text(
                          'Accounts',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 9.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _FlaggedBusinesses extends StatelessWidget {
  const _FlaggedBusinesses();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppColors.accentOf(context);

    return StreamBuilder<QuerySnapshot>(
      stream: AdminService.getFlaggedBusinesses(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          );
        }
        if (snapshot.hasError) {
          return _EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Unable to load listings',
            subtitle: snapshot.error.toString(),
            isError: true,
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const _EmptyState(
            icon: Icons.verified_outlined,
            title: 'No flagged listings',
            subtitle: 'All published businesses are currently in good standing.',
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            28 + MediaQuery.of(context).viewPadding.bottom,
          ),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final name = (data['name'] ?? 'Unnamed Listing').toString();
            final category = (data['category'] ?? '').toString();
            final flagCount = (data['flags'] as num?)?.toInt() ?? 0;
            final flaggedAt = _parseDate(data['flaggedAt']);

            return FadeSlideIn(
              delayMs: (index * 35).clamp(0, 160),
              child: _ModerationCard(
                leadingIcon: Icons.storefront_outlined,
                title: name,
                meta: [
                  if (category.isNotEmpty) category,
                  if (flaggedAt != null)
                    'Reported ${DateFormat('MMM d, y').format(flaggedAt)}',
                ].join(' · '),
                badgeLabel: '$flagCount ${flagCount == 1 ? 'flag' : 'flags'}',
                badgeIsAlert: true,
                onTap: () => _showBusinessActions(context, doc),
                outlineColor: scheme.outline,
              ),
            );
          },
        );
      },
    );
  }

  void _showBusinessActions(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final businessName = (data['name'] ?? 'this listing').toString();
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    _showActionSheet(
      context,
      title: businessName,
      subtitle: 'Listing Moderation',
      actions: [
        _SheetAction(
          icon: Icons.check_circle_outline_rounded,
          title: 'Dismiss Flags',
          subtitle: 'Clear all reports and adjust the owner flag count',
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Dismiss Flags',
              message:
                  'Clear all reports on "$businessName" and update the owner record?',
              confirmLabel: 'Dismiss Flags',
            );
            if (!confirmed) return;
            try {
              await AdminService.clearBusinessFlags(doc);
              provider.invalidateBusinesses();
              if (!context.mounted) return;
              Sonner.success(
                context,
                'Flags dismissed',
                description: '$businessName is back in good standing.',
              );
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Action failed', description: '$e');
            }
          },
        ),
        _SheetAction(
          icon: Icons.delete_forever_outlined,
          title: 'Delete Listing',
          subtitle: 'Permanently remove this business from the directory',
          isDestructive: true,
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Delete Listing',
              message:
                  'Permanently delete "$businessName"? This action cannot be undone.',
              confirmLabel: 'Delete',
              isDestructive: true,
            );
            if (!confirmed) return;
            try {
              await AdminService.deleteBusiness(doc);
              provider.invalidateBusinesses();
              if (!context.mounted) return;
              Sonner.success(
                context,
                'Listing deleted',
                description: '$businessName has been removed.',
              );
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Delete failed', description: '$e');
            }
          },
        ),
      ],
    );
  }
}

class _FlaggedReviews extends StatelessWidget {
  const _FlaggedReviews();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppColors.accentOf(context);

    return StreamBuilder<QuerySnapshot>(
      stream: AdminService.getFlaggedReviews(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          );
        }
        if (snapshot.hasError) {
          return _EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Unable to load reviews',
            subtitle: snapshot.error.toString(),
            isError: true,
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const _EmptyState(
            icon: Icons.verified_outlined,
            title: 'No flagged reviews',
            subtitle: 'Community feedback has no pending moderation items.',
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            28 + MediaQuery.of(context).viewPadding.bottom,
          ),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final comment = (data['comment'] ?? 'No comment').toString();
            final rating = ((data['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
            final flagCount = (data['flags'] as num?)?.toInt() ?? 0;
            final reviewer = (data['name'] ?? 'Customer').toString();
            final flaggedAt = _parseDate(data['flaggedAt']);

            return FadeSlideIn(
              delayMs: (index * 35).clamp(0, 160),
              child: _ModerationCard(
                leadingIcon: Icons.chat_bubble_outline_rounded,
                title: comment,
                maxTitleLines: 2,
                meta: [
                  reviewer,
                  '$rating/5 stars',
                  if (flaggedAt != null) DateFormat('MMM d').format(flaggedAt),
                ].join(' · '),
                badgeLabel: '$flagCount ${flagCount == 1 ? 'flag' : 'flags'}',
                badgeIsAlert: true,
                onTap: () => _showReviewActions(context, doc),
                outlineColor: scheme.outline,
              ),
            );
          },
        );
      },
    );
  }

  void _showReviewActions(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final reviewer = (data['name'] ?? 'Customer').toString();
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    _showActionSheet(
      context,
      title: 'Review by $reviewer',
      subtitle: 'Review Moderation',
      actions: [
        _SheetAction(
          icon: Icons.check_circle_outline_rounded,
          title: 'Dismiss Flags',
          subtitle: 'Restore this review and adjust the reviewer flag count',
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Dismiss Flags',
              message: 'Clear all reports on this review by $reviewer?',
              confirmLabel: 'Dismiss Flags',
            );
            if (!confirmed) return;
            try {
              await AdminService.clearReviewFlags(doc);
              provider.invalidateReviews();
              if (!context.mounted) return;
              Sonner.success(context, 'Review flags dismissed');
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Action failed', description: '$e');
            }
          },
        ),
        _SheetAction(
          icon: Icons.delete_forever_outlined,
          title: 'Delete Review',
          subtitle: 'Permanently remove this review from the platform',
          isDestructive: true,
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Delete Review',
              message:
                  'Permanently delete this review by $reviewer? This cannot be undone.',
              confirmLabel: 'Delete',
              isDestructive: true,
            );
            if (!confirmed) return;
            try {
              await AdminService.deleteReview(doc);
              provider.invalidateReviews();
              if (!context.mounted) return;
              Sonner.success(context, 'Review deleted');
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Delete failed', description: '$e');
            }
          },
        ),
      ],
    );
  }
}

class _FlaggedUsers extends StatefulWidget {
  const _FlaggedUsers();

  @override
  State<_FlaggedUsers> createState() => _FlaggedUsersState();
}

class _FlaggedUsersState extends State<_FlaggedUsers> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppColors.accentOf(context);

    return StreamBuilder<QuerySnapshot>(
      stream: AdminService.getFlaggedUsers(),
      builder: (context, flaggedSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: AdminService.getSuspendedUsers(),
          builder: (context, suspendedSnap) {
            final waiting =
                flaggedSnap.connectionState == ConnectionState.waiting &&
                    suspendedSnap.connectionState == ConnectionState.waiting &&
                    !flaggedSnap.hasData &&
                    !suspendedSnap.hasData;
            if (waiting) {
              return Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: accent,
                ),
              );
            }
            if (flaggedSnap.hasError && suspendedSnap.hasError) {
              return _EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Unable to load accounts',
                subtitle: flaggedSnap.error.toString(),
                isError: true,
              );
            }

            final merged = <String, DocumentSnapshot>{};
            for (final d in flaggedSnap.data?.docs ?? const []) {
              merged[d.id] = d;
            }
            for (final d in suspendedSnap.data?.docs ?? const []) {
              merged[d.id] = d;
            }

            final allDocs = merged.values.toList()
              ..sort((a, b) {
                final aData = a.data() as Map<String, dynamic>? ?? {};
                final bData = b.data() as Map<String, dynamic>? ?? {};
                final aBanned = (aData['status'] ?? 'active') == 'banned';
                final bBanned = (bData['status'] ?? 'active') == 'banned';
                if (aBanned != bBanned) return aBanned ? -1 : 1;
                final aFlags =
                    (aData['totalFlagsReceived'] as num?)?.toInt() ?? 0;
                final bFlags =
                    (bData['totalFlagsReceived'] as num?)?.toInt() ?? 0;
                return bFlags.compareTo(aFlags);
              });

            final flaggedCount = allDocs.where((d) {
              final data = d.data() as Map<String, dynamic>? ?? {};
              return ((data['totalFlagsReceived'] as num?)?.toInt() ?? 0) > 0;
            }).length;
            final suspendedCount = allDocs.where((d) {
              final data = d.data() as Map<String, dynamic>? ?? {};
              return (data['status'] ?? 'active') == 'banned';
            }).length;

            final docs = allDocs.where((d) {
              final data = d.data() as Map<String, dynamic>? ?? {};
              final flags = (data['totalFlagsReceived'] as num?)?.toInt() ?? 0;
              final banned = (data['status'] ?? 'active') == 'banned';
              if (_filter == 'flagged') return flags > 0;
              if (_filter == 'suspended') return banned;
              return true;
            }).toList();

            final chips = [
              ('all', 'All (${allDocs.length})'),
              ('flagged', 'Flagged ($flaggedCount)'),
              ('suspended', 'Suspended ($suspendedCount)'),
            ];

            return ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                28 + MediaQuery.of(context).viewPadding.bottom,
              ),
              children: [
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: chips.map((entry) {
                        final (key, label) = entry;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _filter == key,
                            onSelected: (_) => setState(() => _filter = key),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (docs.isEmpty)
                  _EmptyState(
                    icon: Icons.verified_user_outlined,
                    title: _filter == 'suspended'
                        ? 'No suspended accounts'
                        : (_filter == 'flagged'
                            ? 'No flagged accounts'
                            : 'No accounts need attention'),
                    subtitle: _filter == 'suspended'
                        ? 'All user accounts currently have active access.'
                        : 'No users match the selected moderation filter.',
                  )
                else
                  ...docs.asMap().entries.map((entry) {
                    final doc = entry.value;
                    final data = doc.data() as Map<String, dynamic>;
                    final email = (data['email'] ?? 'No email').toString();
                    final role = (data['role'] ?? 'user').toString();
                    final flagCount =
                        (data['totalFlagsReceived'] as num?)?.toInt() ?? 0;
                    final isBanned = (data['status'] ?? 'active') == 'banned';
                    final banReason = (data['banReason'] ?? '').toString();
                    final joined =
                        _parseDate(data['created_at'] ?? data['createdAt']);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FadeSlideIn(
                        delayMs: (entry.key * 35).clamp(0, 160),
                        child: _ModerationCard(
                          leadingIcon: isBanned
                              ? Icons.block_rounded
                              : Icons.person_outline_rounded,
                          title: email,
                          meta: [
                            role.toUpperCase(),
                            '$flagCount ${flagCount == 1 ? 'flag' : 'flags'}',
                            if (isBanned)
                              banReason == 'auto_flag_threshold'
                                  ? 'Auto-suspended (5+ flags)'
                                  : 'Suspended by admin'
                            else if (joined != null)
                              'Joined ${DateFormat('MMM d, y').format(joined)}',
                          ].join(' · '),
                          badgeLabel: isBanned ? 'SUSPENDED' : 'ACTIVE',
                          badgeIsAlert: isBanned,
                          onTap: () => _showUserActions(context, doc),
                          outlineColor: scheme.outline,
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }

  void _showUserActions(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final email = (data['email'] ?? 'this account').toString();
    final isBanned = (data['status'] ?? 'active') == 'banned';

    _showActionSheet(
      context,
      title: email,
      subtitle: 'Account Moderation',
      actions: [
        _SheetAction(
          icon: Icons.restart_alt_rounded,
          title: 'Reset Flag Count',
          subtitle: isBanned
              ? 'Clears flags only — account stays suspended until restored'
              : 'Clear the aggregate flag tally for this account',
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Reset Flag Count',
              message: isBanned
                  ? 'Reset all received flags for $email to zero?\n\nThis account is still suspended and will remain under Suspended until you tap Restore Account.'
                  : 'Reset all received flags for $email to zero?',
              confirmLabel: 'Reset',
            );
            if (!confirmed) return;
            try {
              await AdminService.resetUserFlags(doc);
              if (!context.mounted) return;
              Sonner.success(
                context,
                'Flags reset',
                description: isBanned
                    ? '$email remains suspended until restored.'
                    : '$email now has zero active flags.',
              );
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Action failed', description: '$e');
            }
          },
        ),
        if (!isBanned)
          _SheetAction(
            icon: Icons.block_rounded,
            title: 'Suspend Account',
            subtitle: 'Block this user from signing in or using the app',
            isDestructive: true,
            onTap: () async {
              final confirmed = await Sonner.confirm(
                context,
                title: 'Suspend Account',
                message:
                    'Suspend $email? They will be signed out and blocked from accessing the app.',
                confirmLabel: 'Suspend',
                isDestructive: true,
              );
              if (!confirmed) return;
              try {
                await AdminService.setUserBanned(doc, true);
                if (!context.mounted) return;
                Sonner.success(
                  context,
                  'Account suspended',
                  description: '$email can no longer sign in.',
                );
              } catch (e) {
                if (!context.mounted) return;
                Sonner.error(context, 'Suspend failed', description: '$e');
              }
            },
          )
        else
          _SheetAction(
            icon: Icons.settings_backup_restore_rounded,
            title: 'Restore Account',
            subtitle: 'Re-enable sign-in and platform access',
            onTap: () async {
              final confirmed = await Sonner.confirm(
                context,
                title: 'Restore Account',
                message: 'Restore full access for $email?',
                confirmLabel: 'Restore',
              );
              if (!confirmed) return;
              try {
                await AdminService.setUserBanned(doc, false);
                if (!context.mounted) return;
                Sonner.success(
                  context,
                  'Account restored',
                  description: '$email can sign in again.',
                );
              } catch (e) {
                if (!context.mounted) return;
                Sonner.error(context, 'Restore failed', description: '$e');
              }
            },
          ),
        _SheetAction(
          icon: Icons.delete_forever_outlined,
          title: 'Delete Account Record',
          subtitle: 'Permanently remove this profile from Firestore',
          isDestructive: true,
          onTap: () async {
            final confirmed = await Sonner.confirm(
              context,
              title: 'Delete Account Record',
              message:
                  'Permanently delete the Firestore profile for $email? This cannot be undone.',
              confirmLabel: 'Delete',
              isDestructive: true,
            );
            if (!confirmed) return;
            try {
              await AdminService.deleteUser(doc.id, email: email);
              if (!context.mounted) return;
              Sonner.success(context, 'Account record deleted');
            } catch (e) {
              if (!context.mounted) return;
              Sonner.error(context, 'Delete failed', description: '$e');
            }
          },
        ),
      ],
    );
  }
}

class _AuditLogView extends StatelessWidget {
  const _AuditLogView();

  String _humanAction(String code) {
    return switch (code) {
      'DISMISSED_FLAGS' => 'Dismissed flags',
      'DELETED_LISTING' => 'Deleted listing',
      'DELETED_REVIEW' => 'Deleted review',
      'RESET_FLAGS' => 'Reset account flags',
      'SUSPENDED_ACCOUNT' => 'Suspended account',
      'RESTORED_ACCOUNT' => 'Restored account',
      'DELETED_ACCOUNT' => 'Deleted account',
      'APPROVED_VERIFICATION' => 'Approved verification',
      'DECLINED_VERIFICATION' => 'Declined verification',
      _ => code.replaceAll('_', ' '),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);

    return StreamBuilder<QuerySnapshot>(
      stream: AdminService.getAuditLogs(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          );
        }
        if (snapshot.hasError) {
          return _EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Unable to load audit log',
            subtitle: snapshot.error.toString(),
            isError: true,
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const _EmptyState(
            icon: Icons.history_rounded,
            title: 'No moderation activity yet',
            subtitle:
                'Every flag dismissal, suspension, verification, and deletion will be logged here.',
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            28 + MediaQuery.of(context).viewPadding.bottom,
          ),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final action = _humanAction((data['action'] ?? '').toString());
            final target = (data['targetLabel'] ?? '').toString();
            final adminEmail = (data['adminEmail'] ?? 'Admin').toString();
            final details = (data['details'] ?? '').toString().trim();
            final ts = _parseDate(data['createdAt']);

            return Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: scheme.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.history_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$action · $target',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              details,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            ts != null
                                ? '$adminEmail · ${DateFormat('MMM d, y · h:mm a').format(ts)}'
                                : adminEmail,
                            style: AppTypography.numeric(
                              context,
                              size: 10.5,
                              weight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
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
}

class _ModerationCard extends StatelessWidget {
  final IconData leadingIcon;
  final String title;
  final int maxTitleLines;
  final String meta;
  final String badgeLabel;
  final bool badgeIsAlert;
  final VoidCallback onTap;
  final Color outlineColor;

  const _ModerationCard({
    required this.leadingIcon,
    required this.title,
    this.maxTitleLines = 1,
    required this.meta,
    required this.badgeLabel,
    required this.badgeIsAlert,
    required this.onTap,
    required this.outlineColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeBg = badgeIsAlert
        ? scheme.errorContainer.withValues(alpha: 0.8)
        : (isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg);
    final badgeFg = badgeIsAlert
        ? scheme.error
        : (isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: outlineColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  leadingIcon,
                  size: 21,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: maxTitleLines,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isError;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 40,
              color: isError ? scheme.error : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.display(context, size: 21),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetAction {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDestructive;
  final Future<void> Function() onTap;

  const _SheetAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isDestructive = false,
    required this.onTap,
  });
}

void _showActionSheet(
  BuildContext rootContext, {
  required String title,
  required String subtitle,
  required List<_SheetAction> actions,
}) {
  final scheme = Theme.of(rootContext).colorScheme;
  showModalBottomSheet(
    context: rootContext,
    useSafeArea: true,
    backgroundColor: scheme.surface,
    builder: (sheetCtx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.of(sheetCtx).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            subtitle.toUpperCase(),
            style: Theme.of(sheetCtx).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 0.7,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.display(sheetCtx, size: 20),
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: scheme.outline),
          const SizedBox(height: 6),
          ...actions.map(
            (action) => ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 2,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: Icon(
                action.icon,
                color: action.isDestructive
                    ? scheme.error
                    : scheme.onSurfaceVariant,
              ),
              title: Text(
                action.title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: action.isDestructive ? scheme.error : scheme.onSurface,
                ),
              ),
              subtitle: Text(
                action.subtitle,
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              onTap: () {
                Navigator.pop(sheetCtx);
                action.onTap();
              },
            ),
          ),
        ],
      ),
    ),
  );
}

DateTime? _parseDate(dynamic raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  return null;
}
