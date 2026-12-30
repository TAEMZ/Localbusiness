import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';

/// Owner queue displaying incoming customer booking/inquiry requests with
/// one-tap Confirm and Decline actions that notify the requester.
class OwnerInquiriesPage extends StatelessWidget {
  final String creatorId;

  const OwnerInquiriesPage({super.key, required this.creatorId});

  Future<void> _respond(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
    String nextStatus,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('inquiries')
          .doc(docId)
          .update({
        'status': nextStatus,
        'respondedAt': FieldValue.serverTimestamp(),
      });

      final customerUid = (data['userId'] ?? '').toString();
      if (customerUid.isNotEmpty) {
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(customerUid)
              .collection('notifications')
              .add({
            'type': 'booking_$nextStatus',
            'title': nextStatus == 'confirmed'
                ? 'Request confirmed'
                : 'Request declined',
            'body':
                '${data['businessName'] ?? 'Business'} ${nextStatus == 'confirmed' ? 'confirmed' : 'declined'} your request for ${data['requestedDate'] ?? ''}.',
            'businessId': (data['businessId'] ?? '').toString(),
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }

      if (!context.mounted) return;
      Sonner.success(
        context,
        nextStatus == 'confirmed' ? 'Request confirmed' : 'Request declined',
      );
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Failed to update request', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.inquiries,
          style: AppTypography.display(context, size: 22),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('inquiries')
            .where('creatorId', isEqualTo: creatorId)
            .snapshots(),
        builder: (ctx, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = [...snap.data!.docs]..sort((a, b) {
              final ta = a.data()['createdAt'] as Timestamp?;
              final tb = b.data()['createdAt'] as Timestamp?;
              if (ta == null && tb == null) return 0;
              if (ta == null) return 1;
              if (tb == null) return -1;
              return tb.compareTo(ta);
            });

          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'No booking or inquiry requests yet.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
              22,
              12,
              22,
              28 + MediaQuery.of(context).viewPadding.bottom,
            ),
            itemCount: docs.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: scheme.outline),
            itemBuilder: (_, i) {
              final doc = docs[i];
              final data = doc.data();
              final status = (data['status'] ?? 'pending').toString();
              final isPending = status == 'pending';
              final service = (data['service'] ?? '').toString().trim();
              final note = (data['note'] ?? '').toString().trim();

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (data['businessName'] ?? 'Listing').toString(),
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                            color: status == 'confirmed'
                                ? accent
                                : (status == 'declined'
                                    ? scheme.error
                                    : scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${data['userName'] ?? 'Guest'} · ${data['partySize'] ?? 1} guests · ${data['requestedDate'] ?? ''}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Phone: ${data['phone'] ?? 'N/A'}',
                      style: AppTypography.numeric(
                        context,
                        size: 12.5,
                        weight: FontWeight.w500,
                        letterSpacing: 0,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (service.isNotEmpty || note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (service.isNotEmpty) service,
                          if (note.isNotEmpty) note,
                        ].join(' · '),
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (isPending) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: accent,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            onPressed: () =>
                                _respond(context, doc.id, data, 'confirmed'),
                            child: Text(l.confirm),
                          ),
                          const SizedBox(width: 12),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.error,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            onPressed: () =>
                                _respond(context, doc.id, data, 'declined'),
                            child: Text(l.decline),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
