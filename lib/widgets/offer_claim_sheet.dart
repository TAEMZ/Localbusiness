import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Generates, persists, and displays redeemable promo codes + QR for an offer.
class OfferClaimSheet extends StatefulWidget {
  final Map<String, dynamic> offer;

  const OfferClaimSheet({super.key, required this.offer});

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> offer,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => OfferClaimSheet(offer: offer),
    );
  }

  @override
  State<OfferClaimSheet> createState() => _OfferClaimSheetState();
}

class _OfferClaimSheetState extends State<OfferClaimSheet> {
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  bool _loading = true;
  bool _claiming = false;
  Map<String, dynamic>? _existingClaim;
  String? _claimDocId;

  String get _offerId => (widget.offer['id'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _loadExistingClaim();
  }

  Future<void> _loadExistingClaim() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _offerId.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('offerClaims')
          .where('offerId', isEqualTo: _offerId)
          .where('userId', isEqualTo: uid)
          .limit(1)
          .get();
      if (!mounted) return;
      if (snap.docs.isNotEmpty) {
        _claimDocId = snap.docs.first.id;
        _existingClaim = snap.docs.first.data();
      }
    } catch (e) {
      debugPrint('OfferClaimSheet load failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _generateCode() {
    final rnd = Random.secure();
    final chars =
        List.generate(5, (_) => _alphabet[rnd.nextInt(_alphabet.length)]).join();
    return 'AG-$chars';
  }

  Future<void> _claimCode() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Sonner.warning(context, 'Please sign in to claim this offer.');
      return;
    }
    setState(() => _claiming = true);
    try {
      final code = _generateCode();
      final payload = <String, dynamic>{
        'offerId': _offerId,
        'offerTitle': (widget.offer['title'] ?? 'Offer').toString(),
        'businessId': (widget.offer['businessId'] ?? '').toString(),
        'businessName': (widget.offer['businessName'] ?? 'Business').toString(),
        'creatorId': (widget.offer['creatorId'] ?? '').toString(),
        'userId': user.uid,
        'userEmail': user.email ?? '',
        'code': code,
        'status': 'claimed',
        'claimedAt': FieldValue.serverTimestamp(),
      };
      final ref = await FirebaseFirestore.instance
          .collection('offerClaims')
          .add(payload);

      try {
        await FirebaseFirestore.instance
            .collection('offers')
            .doc(_offerId)
            .update({'claimCount': FieldValue.increment(1)});
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _claimDocId = ref.id;
        _existingClaim = {...payload, 'status': 'claimed'};
      });
      Sonner.success(context, 'Offer code claimed', description: code);
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Could not claim offer', description: '$e');
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final l = AppLocalizations.of(context)!;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    final title = (widget.offer['title'] ?? 'Special Offer').toString();
    final discount = (widget.offer['discount'] ?? '').toString();
    final bizName = (widget.offer['businessName'] ?? '').toString();
    final code = (_existingClaim?['code'] ?? '').toString();
    final redeemed = (_existingClaim?['status'] ?? '') == 'redeemed';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + sysBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 3.5,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (discount.isNotEmpty)
            Text(
              discount.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: accent,
              ),
            ),
          const SizedBox(height: 4),
          Text(title, style: AppTypography.display(context, size: 22)),
          if (bizName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              bizName,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Divider(height: 1, color: scheme.outline),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_existingClaim != null && code.isNotEmpty) ...[
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outline),
                ),
                child: QrImageView(
                  data: 'addisguide:offer:$_claimDocId:$code',
                  size: 168,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              code,
              textAlign: TextAlign.center,
              style: AppTypography.numeric(
                context,
                size: 26,
                letterSpacing: 3,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              redeemed
                  ? l.redeemed.toUpperCase()
                  : 'Show this code or QR to staff to redeem',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: redeemed ? accent : scheme.onSurfaceVariant,
                fontWeight: redeemed ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  Sonner.success(context, 'Code copied', description: code);
                },
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: const Text('Copy Code'),
              ),
            ),
          ] else ...[
            Text(
              'Claim your unique redemption code to unlock this offer in store. The business owner can verify and redeem it with one tap.',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _claiming ? null : _claimCode,
                child: Text(_claiming ? 'Generating...' : l.claim_offer),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Owner bottom sheet showing all claimed promo codes for an offer with
/// one-tap Mark Redeemed controls.
class OwnerOfferClaimsSheet extends StatelessWidget {
  final Map<String, dynamic> offer;

  const OwnerOfferClaimsSheet({super.key, required this.offer});

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> offer,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => OwnerOfferClaimsSheet(offer: offer),
    );
  }

  Future<void> _markRedeemed(
    BuildContext context,
    String claimId,
    String offerId,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('offerClaims')
          .doc(claimId)
          .update({
        'status': 'redeemed',
        'redeemedAt': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance
          .collection('offers')
          .doc(offerId)
          .update({'redemptionCount': FieldValue.increment(1)});
      if (!context.mounted) return;
      Sonner.success(context, 'Marked as redeemed');
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Could not redeem code', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final offerId = (offer['id'] ?? '').toString();

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.38,
      maxChildSize: 0.9,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 3.5,
            decoration: BoxDecoration(
              color: scheme.outline,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Claimed Codes',
                    style: AppTypography.display(context, size: 22),
                  ),
                ),
                Text(
                  (offer['title'] ?? '').toString(),
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outline),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('offerClaims')
                  .where('offerId', isEqualTo: offerId)
                  .snapshots(),
              builder: (ctx, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'No customers have claimed this code yet.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  controller: scrollCtrl,
                  padding: EdgeInsets.fromLTRB(
                    22,
                    8,
                    22,
                    24 + MediaQuery.of(context).viewPadding.bottom,
                  ),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: scheme.outline),
                  itemBuilder: (_, i) {
                    final doc = docs[i];
                    final data = doc.data();
                    final code = (data['code'] ?? '').toString();
                    final email = (data['userEmail'] ?? 'Customer').toString();
                    final redeemed = (data['status'] ?? '') == 'redeemed';

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  code,
                                  style: AppTypography.numeric(
                                    context,
                                    size: 16,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (redeemed)
                            Text(
                              'REDEEMED',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: accent,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: () =>
                                  _markRedeemed(context, doc.id, offerId),
                              child: const Text('Redeem'),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
