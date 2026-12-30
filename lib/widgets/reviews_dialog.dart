import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/cloudinary_service.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class ReviewPage extends StatefulWidget {
  final String businessId;
  final Map<String, dynamic>? reviewData;

  const ReviewPage({super.key, required this.businessId, this.reviewData});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final _nameController = TextEditingController();
  final _commentController = TextEditingController();
  final _spendController = TextEditingController();
  double _rating = 5.0;
  bool _isSaving = false;
  final Set<String> _selectedTags = {};
  final List<File> _pickedPhotos = [];
  List<String> _existingPhotos = [];

  static const _quickTags = [
    'Friendly staff',
    'Great value',
    'Clean space',
    'Fast service',
    'Warm atmosphere',
    'Recommended',
  ];

  static const _ratingTitles = {
    1: 'Needs work',
    2: 'Below expectations',
    3: 'Solid experience',
    4: 'Thoroughly enjoyed',
    5: 'Unforgettable',
  };

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (widget.reviewData != null) {
      _nameController.text = (widget.reviewData?['name'] ?? '').toString();
      _commentController.text = (widget.reviewData?['comment'] ?? '').toString();
      _rating = (widget.reviewData?['rating'] as num?)?.toDouble() ?? 5.0;
      final existingSpend = widget.reviewData?['approxSpend'];
      if (existingSpend is num && existingSpend > 0) {
        _spendController.text = existingSpend.round().toString();
      }
      _existingPhotos = List<String>.from(
        (widget.reviewData?['images'] as List<dynamic>?) ?? const [],
      );
    } else if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      _nameController.text = user.displayName!;
    } else if (user?.email != null) {
      _nameController.text = user!.email!.split('@').first;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _commentController.dispose();
    _spendController.dispose();
    super.dispose();
  }

  Future<String?> _fetchCreatorId(String businessId) async {
    final cached = Provider.of<BusinessProvider>(context, listen: false)
        .businessById(businessId);
    if (cached?['creatorId'] != null) {
      return cached!['creatorId'].toString();
    }
    final doc = await FirebaseFirestore.instance
        .collection('businesses')
        .doc(businessId)
        .get();
    if (!doc.exists) return null;
    return doc.data()?['creatorId'] as String?;
  }

  String _composeComment() {
    final body = _commentController.text.trim();
    if (_selectedTags.isEmpty) return body;
    final tagLine = _selectedTags.join(' · ');
    return body.isEmpty ? tagLine : '$tagLine — $body';
  }

  int get _totalPhotoCount => _existingPhotos.length + _pickedPhotos.length;

  Future<void> _pickPhotos() async {
    final remaining = 3 - _totalPhotoCount;
    if (remaining <= 0) {
      Sonner.info(context, 'Maximum 3 photos per review');
      return;
    }
    final picker = ImagePicker();
    final files = await picker.pickMultiImage(imageQuality: 80);
    if (!mounted || files.isEmpty) return;
    setState(() {
      _pickedPhotos.addAll(files.take(remaining).map((f) => File(f.path)));
    });
  }

  Future<void> _saveReview() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      Sonner.info(context, 'Sign in to publish a review.');
      return;
    }
    if (_nameController.text.trim().isEmpty) {
      Sonner.warning(context, 'Display name required');
      return;
    }

    setState(() => _isSaving = true);
    final localization = AppLocalizations.of(context)!;
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    try {
      final reviewedId = await _fetchCreatorId(widget.businessId);
      if (!mounted) return;
      if (reviewedId == null) {
        setState(() => _isSaving = false);
        Sonner.error(context, localization.fetch_business_error);
        return;
      }

      final reviewsRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('reviews');

      final uploadedUrls = _pickedPhotos.isNotEmpty
          ? await CloudinaryService.uploadMultiple(
              _pickedPhotos,
              folder: 'local_business_reviews',
            )
          : const <String>[];
      final allImages = [..._existingPhotos, ...uploadedUrls];

      final comment = _composeComment();
      final parsedSpend = double.tryParse(_spendController.text.trim());
      final spendValue =
          parsedSpend != null && parsedSpend > 0 ? parsedSpend : null;
      final cachedBiz = provider.businessById(widget.businessId);
      final bizName = (cachedBiz?['name'] ?? 'your listing').toString();

      final existingReviewId = widget.reviewData?['id']?.toString() ??
          provider.userReviewForBusiness(widget.businessId, userId)?['id']
              ?.toString();

      if (existingReviewId != null && existingReviewId.isNotEmpty) {
        await reviewsRef.doc(existingReviewId).update({
          'name': _nameController.text.trim(),
          'rating': _rating,
          'comment': comment,
          'images': allImages,
          if (spendValue != null)
            'approxSpend': spendValue
          else
            'approxSpend': FieldValue.delete(),
          'updated_at': FieldValue.serverTimestamp(),
          'reviewedId': reviewedId,
        });
        provider.invalidateReviews();
        if (!mounted) return;
        Sonner.success(
          context,
          'Review updated',
          description: 'Your feedback has been saved.',
        );
      } else {
        await reviewsRef.add({
          'business_id': widget.businessId,
          'name': _nameController.text.trim(),
          'rating': _rating,
          'comment': comment,
          'images': allImages,
          if (spendValue != null) 'approxSpend': spendValue,
          'created_at': FieldValue.serverTimestamp(),
          'reviewedId': reviewedId,
        });
        await NotificationService.notifyOwnerNewReview(
          ownerUid: reviewedId,
          businessId: widget.businessId,
          businessName: bizName,
          reviewerName: _nameController.text.trim(),
          rating: _rating,
        );
        provider.invalidateReviews();
        if (!mounted) return;
        Sonner.success(
          context,
          'Review published',
          description: 'Thank you for sharing your experience.',
        );
      }
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      Sonner.error(
        context,
        'Could not save review',
        description: localization.error_saving_review,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final localization = AppLocalizations.of(context)!;
    final isEditing = widget.reviewData != null;

    final business =
        Provider.of<BusinessProvider>(context).businessById(widget.businessId);
    final businessName = (business?['name'] ?? 'Business').toString();
    final category = (business?['category'] ?? '').toString();
    final images = (business?['images'] as List<dynamic>?)?.cast<String>() ?? [];
    final ratingInt = _rating.toInt().clamp(1, 5);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? localization.edit_review : localization.write_review),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            // Editorial Listing Context Card
            FadeSlideIn(
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 60,
                          height: 60,
                          child: SmartImage(
                            url: images.isNotEmpty ? images.first : '',
                            category: category,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (category.isNotEmpty)
                              Text(
                                category.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  color: accent,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.display(context, size: 19),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Expressive Star Rating Card
            FadeSlideIn(
              delayMs: 60,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 22,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'YOUR RATING',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          _ratingTitles[ratingInt] ?? '',
                          key: ValueKey(ratingInt),
                          style: AppTypography.display(
                            context,
                            size: 24,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (index) {
                          final star = index + 1;
                          final active = star <= ratingInt;
                          return IconButton(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() => _rating = star.toDouble());
                            },
                            iconSize: 40,
                            icon: AnimatedScale(
                              scale: active ? 1.08 : 0.94,
                              duration: const Duration(milliseconds: 140),
                              child: Icon(
                                active
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: active
                                    ? AppColors.ratingStar
                                    : scheme.outline,
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Quick Highlights
            FadeSlideIn(
              delayMs: 110,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HIGHLIGHTS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: selected,
                        onSelected: (val) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (val) {
                              _selectedTags.add(tag);
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            FadeSlideIn(
              delayMs: 150,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: localization.your_name,
                      prefixIcon:
                          const Icon(Icons.person_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _commentController,
                    maxLines: 5,
                    maxLength: 500,
                    style: textTheme.bodyMedium?.copyWith(height: 1.5),
                    decoration: InputDecoration(
                      labelText: localization.comments,
                      alignLabelWithHint: true,
                      hintText:
                          'Tell others about the atmosphere, service, or standout moments…',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _spendController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Approx. spent per person in ETB (optional)',
                      hintText: 'e.g. 450',
                      prefixIcon: Icon(Icons.payments_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'PHOTOS ($_totalPhotoCount/3)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      if (_totalPhotoCount < 3)
                        TextButton.icon(
                          onPressed: _isSaving ? null : _pickPhotos,
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 18,
                          ),
                          label: const Text('Add Photos'),
                        ),
                    ],
                  ),
                  if (_totalPhotoCount > 0) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 76,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _totalPhotoCount,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, index) {
                          final isExisting = index < _existingPhotos.length;
                          return Stack(
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: scheme.outline),
                                ),
                                child: isExisting
                                    ? SmartImage(
                                        url: _existingPhotos[index],
                                        category: category,
                                      )
                                    : Image.file(
                                        _pickedPhotos[
                                            index - _existingPhotos.length],
                                        fit: BoxFit.cover,
                                      ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Semantics(
                                  button: true,
                                  label: 'Remove photo',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      setState(() {
                                        if (isExisting) {
                                          _existingPhotos.removeAt(index);
                                        } else {
                                          _pickedPhotos.removeAt(
                                            index - _existingPhotos.length,
                                          );
                                        }
                                      });
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.black
                                              .withValues(alpha: 0.72),
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton(
                            onPressed:
                                _isSaving ? null : () => Navigator.pop(context),
                            child: Text(localization.cancel),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isSaving ? null : _saveReview,
                            child: _isSaving
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: scheme.onPrimary,
                                    ),
                                  )
                                : Text(
                                    isEditing
                                        ? 'Save Review'
                                        : 'Publish Review',
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
