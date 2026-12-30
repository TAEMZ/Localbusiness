import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/smart_image.dart';

/// Clean, uniform-bordered recessed card for official owner responses.
/// Intentionally avoids non-uniform left borders on rounded rectangles (which
/// bend into uneven strokes in Flutter rendering).
class OwnerReplyCard extends StatelessWidget {
  final String reply;
  final dynamic repliedAt;
  final String? businessName;

  const OwnerReplyCard({
    super.key,
    required this.reply,
    this.repliedAt,
    this.businessName,
  });

  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final clean = reply.trim();
    if (clean.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = _formatDate(repliedAt);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.subdirectory_arrow_right_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  businessName != null && businessName!.trim().isNotEmpty
                      ? 'Reply from ${businessName!.trim()}'
                      : 'Owner response',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
              if (dateLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  dateLabel,
                  style: AppTypography.numeric(
                    context,
                    size: 10.5,
                    weight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            clean,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.88),
              height: 1.48,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle metallic verified check mark for admin-approved business listings.
class VerifiedBadge extends StatelessWidget {
  final double size;
  final Color? color;

  const VerifiedBadge({super.key, this.size = 16, this.color});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Verified account',
      child: Semantics(
        label: 'Verified account',
        child: Icon(
          Icons.verified_rounded,
          size: size,
          color: color ?? const Color(0xFF1D9BF0),
        ),
      ),
    );
  }
}

/// Compact horizontal strip of customer review photos with fullscreen preview.
class ReviewPhotoStrip extends StatelessWidget {
  final List<String> imageUrls;
  final String? category;

  const ReviewPhotoStrip({
    super.key,
    required this.imageUrls,
    this.category,
  });

  void _openPreview(BuildContext context, int initialIndex) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (_) => _FullscreenPhotoDialog(
        imageUrls: imageUrls,
        initialIndex: initialIndex,
        category: category,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 70,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: imageUrls.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) => Semantics(
            button: true,
            label: 'View review photo ${index + 1}',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _openPreview(context, index),
              child: Container(
                width: 70,
                height: 70,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outline),
                ),
                child: SmartImage(
                  url: imageUrls[index],
                  category: category,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FullscreenPhotoDialog extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String? category;

  const _FullscreenPhotoDialog({
    required this.imageUrls,
    required this.initialIndex,
    this.category,
  });

  @override
  State<_FullscreenPhotoDialog> createState() => _FullscreenPhotoDialogState();
}

class _FullscreenPhotoDialogState extends State<_FullscreenPhotoDialog> {
  late final PageController _controller;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: widget.imageUrls.length,
              onPageChanged: (i) => setState(() => _current = i),
              itemBuilder: (_, i) => InteractiveViewer(
                child: Center(
                  child: SmartImage(
                    url: widget.imageUrls[i],
                    category: widget.category,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Close photo',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.6),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            if (widget.imageUrls.length > 1)
              Positioned(
                bottom: 18,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${_current + 1} / ${widget.imageUrls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
