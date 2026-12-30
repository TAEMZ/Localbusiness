import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/offer_claim_sheet.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class OwnerOffersPage extends StatelessWidget {
  final String creatorId;

  const OwnerOffersPage({super.key, required this.creatorId});

  static Future<void> openOfferEditor(
    BuildContext context, {
    required String creatorId,
    required List<Map<String, dynamic>> businesses,
    Map<String, dynamic>? existingOffer,
  }) async {
    if (businesses.isEmpty) {
      Sonner.warning(
        context,
        'Add a listing first',
        description: 'Create a business before publishing promotional offers.',
      );
      return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _OfferEditorSheet(
        creatorId: creatorId,
        businesses: businesses,
        existingOffer: existingOffer,
      ),
    );
    if (saved == true && context.mounted) {
      Provider.of<BusinessProvider>(context, listen: false).invalidateOffers();
    }
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  Future<void> _toggleActive(
    BuildContext context,
    Map<String, dynamic> offer,
    bool nextActive,
  ) async {
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    try {
      await FirebaseFirestore.instance
          .collection('offers')
          .doc(offer['id'] as String)
          .update({'isActive': nextActive});
      provider.invalidateOffers();
      if (!context.mounted) return;
      Sonner.info(context, nextActive ? 'Offer resumed' : 'Offer paused');
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Unable to update offer', description: '$e');
    }
  }

  Future<void> _deleteOffer(
    BuildContext context,
    Map<String, dynamic> offer,
  ) async {
    final confirmed = await Sonner.confirm(
      context,
      title: 'Delete Offer',
      message: 'Remove "${offer['title'] ?? 'this offer'}" permanently?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    try {
      await FirebaseFirestore.instance
          .collection('offers')
          .doc(offer['id'] as String)
          .delete();
      provider.invalidateOffers();
      if (!context.mounted) return;
      Sonner.success(context, 'Offer deleted');
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Unable to delete offer', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;
    final provider = Provider.of<BusinessProvider>(context);
    final businesses = provider.businessesForOwner(creatorId);
    final offers = provider.offersForOwner(creatorId);

    return RefreshIndicator(
      color: AppColors.accentOf(context),
      onRefresh: () => provider.fetchOffers(forceRefresh: true),
      child: offers.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(28, 84, 28, 100),
              children: [
                Center(
                  child: Icon(
                    Icons.local_offer_outlined,
                    size: 46,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No promotional offers yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.display(context, size: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  'Publish seasonal discounts or happy-hour specials to appear across Discover and your listing pages.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: ElevatedButton.icon(
                    onPressed: () => openOfferEditor(
                      context,
                      creatorId: creatorId,
                      businesses: businesses,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('Create Offer'),
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: offers.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final offer = offers[index];
                final title = (offer['title'] ?? 'Special Offer').toString();
                final discount = (offer['discount'] ?? '').toString().trim();
                final desc = (offer['description'] ?? '').toString().trim();
                final bizName =
                    (offer['businessName'] ?? 'Listing').toString().trim();
                final isActive = offer['isActive'] != false;
                final expiresAt = _parseDate(offer['expiresAt']);
                final isExpired =
                    expiresAt != null && expiresAt.isBefore(DateTime.now());
                final statusLabel = isExpired
                    ? 'EXPIRED'
                    : (isActive ? 'ACTIVE' : 'PAUSED');

                return FadeSlideIn(
                  delayMs: (index * 35).clamp(0, 160),
                  child: Card(
                    key: ValueKey('offer-${offer['id']}'),
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (discount.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    discount.toUpperCase(),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  statusLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: isExpired
                                        ? scheme.error
                                        : badgeFg,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Switch.adaptive(
                                value: isActive && !isExpired,
                                onChanged: isExpired
                                    ? null
                                    : (v) => _toggleActive(context, offer, v),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            title,
                            style: AppTypography.display(context, size: 19),
                          ),
                          if (desc.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              desc,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 13.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    bizName,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              if (expiresAt != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.event_outlined,
                                      size: 13.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Ends ${DateFormat('MMM d, y').format(expiresAt)}',
                                      style: AppTypography.numeric(
                                        context,
                                        size: 11,
                                        weight: FontWeight.w500,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.confirmation_number_outlined,
                                    size: 13.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${(offer['claimCount'] as num?)?.toInt() ?? 0} claimed · ${(offer['redemptionCount'] as num?)?.toInt() ?? 0} redeemed',
                                    style: AppTypography.numeric(
                                      context,
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Divider(
                            height: 1,
                            color: scheme.outline.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.qr_code_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Codes'),
                                    onPressed: () =>
                                        OwnerOfferClaimsSheet.show(
                                      context,
                                      offer: offer,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Edit'),
                                    onPressed: () => openOfferEditor(
                                      context,
                                      creatorId: creatorId,
                                      businesses: businesses,
                                      existingOffer: offer,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Delete',
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: scheme.error,
                                ),
                                onPressed: () => _deleteOffer(context, offer),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _OfferEditorSheet extends StatefulWidget {
  final String creatorId;
  final List<Map<String, dynamic>> businesses;
  final Map<String, dynamic>? existingOffer;

  const _OfferEditorSheet({
    required this.creatorId,
    required this.businesses,
    this.existingOffer,
  });

  @override
  State<_OfferEditorSheet> createState() => _OfferEditorSheetState();
}

class _OfferEditorSheetState extends State<_OfferEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _discountController;
  late final TextEditingController _descriptionController;
  late String _selectedBusinessId;
  DateTime? _expiresAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existingOffer;
    _titleController = TextEditingController(
      text: (e?['title'] ?? '').toString(),
    );
    _discountController = TextEditingController(
      text: (e?['discount'] ?? '').toString(),
    );
    _descriptionController = TextEditingController(
      text: (e?['description'] ?? '').toString(),
    );
    final existingBizId = e?['businessId']?.toString();
    final validIds = widget.businesses.map((b) => b['id'].toString()).toSet();
    _selectedBusinessId =
        existingBizId != null && validIds.contains(existingBizId)
            ? existingBizId
            : widget.businesses.first['id'].toString();
    final rawExp = e?['expiresAt'];
    if (rawExp is Timestamp) _expiresAt = rawExp.toDate();
    if (rawExp is DateTime) _expiresAt = rawExp;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _discountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresAt != null && _expiresAt!.isAfter(now)
          ? _expiresAt!
          : now.add(const Duration(days: 14)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _expiresAt = DateTime(
            picked.year,
            picked.month,
            picked.day,
            23,
            59,
          ));
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      Sonner.warning(context, 'Enter an offer title');
      return;
    }
    setState(() => _saving = true);
    final biz = widget.businesses.firstWhere(
      (b) => b['id'].toString() == _selectedBusinessId,
      orElse: () => widget.businesses.first,
    );
    final payload = <String, dynamic>{
      'businessId': _selectedBusinessId,
      'businessName': (biz['name'] ?? 'Listing').toString(),
      'businessCategory': (biz['category'] ?? '').toString(),
      'creatorId': widget.creatorId,
      'title': title,
      'discount': _discountController.text.trim(),
      'description': _descriptionController.text.trim(),
      'isActive': widget.existingOffer?['isActive'] ?? true,
      'expiresAt': _expiresAt != null ? Timestamp.fromDate(_expiresAt!) : null,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      final col = FirebaseFirestore.instance.collection('offers');
      if (widget.existingOffer != null) {
        await col.doc(widget.existingOffer!['id'] as String).update(payload);
      } else {
        payload['createdAt'] = FieldValue.serverTimestamp();
        await col.add(payload);
        await NotificationService.notifyNewOffer(
          businessId: _selectedBusinessId,
          businessName: (biz['name'] ?? 'Listing').toString(),
          offerTitle: title,
          discount: _discountController.text.trim(),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      Sonner.success(
        context,
        widget.existingOffer != null ? 'Offer updated' : 'Offer published',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      Sonner.error(context, 'Unable to save offer', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + (bottomInset > sysBottom ? bottomInset : sysBottom),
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
          const SizedBox(height: 16),
          Text(
            widget.existingOffer != null ? 'Edit Offer' : 'New Offer',
            style: AppTypography.display(context, size: 22),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _selectedBusinessId,
            decoration: const InputDecoration(labelText: 'Business Listing'),
            items: widget.businesses
                .map(
                  (b) => DropdownMenuItem(
                    value: b['id'].toString(),
                    child: Text(
                      (b['name'] ?? 'Listing').toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedBusinessId = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Offer Title',
              hintText: 'Morning Roast Special',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _discountController,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Discount Label (optional)',
              hintText: '15% OFF',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Details (optional)',
              hintText: 'Valid Mon – Fri, 7:00 AM to 11:00 AM',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              alignment: Alignment.centerLeft,
            ),
            onPressed: _pickExpiry,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              _expiresAt != null
                  ? 'Expires ${DateFormat('MMM d, y').format(_expiresAt!)}'
                  : 'Set Expiry Date (optional)',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : Text(
                      widget.existingOffer != null
                          ? 'Save Changes'
                          : 'Publish Offer',
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
