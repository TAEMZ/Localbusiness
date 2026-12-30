import 'package:flutter/material.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:provider/provider.dart';

class BusinessCard extends StatelessWidget {
  final Map<String, dynamic> businessData;
  final VoidCallback? onTap;

  const BusinessCard({
    super.key,
    required this.businessData,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<BusinessProvider>(context);

    final imageUrls =
        (businessData['images'] as List<dynamic>?)?.cast<String>() ?? [];
    final name = (businessData['name'] ?? 'Untitled Business').toString();
    final description =
        (businessData['description'] ?? 'No description added.').toString();
    final category = (businessData['category'] ?? '').toString();
    final city = (businessData['city'] ?? '').toString();
    final phone = (businessData['phone'] ?? '').toString();
    final openingHours = (businessData['opening_hours'] ?? 'N/A').toString();
    final closingHours = (businessData['closing_hours'] ?? 'N/A').toString();
    final hoursStatus = BusinessHours.evaluate(businessData);

    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imageUrls.isNotEmpty)
                    _ImageCarousel(imageUrls: imageUrls, category: category)
                  else
                    SmartImage(url: '', category: category),
                  if (category.isNotEmpty)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            if (provider.isBusinessOwnerVerified(businessData)) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(size: 16),
                            ],
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (hoursStatus.isKnown)
                        _MetaChip(
                          icon: Icons.circle_outlined,
                          label: hoursStatus.label,
                          bg: hoursStatus.isOpen ? badgeBg : Colors.transparent,
                          fg: hoursStatus.isOpen
                              ? badgeFg
                              : scheme.onSurfaceVariant,
                        ),
                      if (city.isNotEmpty)
                        _MetaChip(
                          icon: Icons.location_on_outlined,
                          label: city,
                          bg: badgeBg,
                          fg: badgeFg,
                        ),
                      _MetaChip(
                        icon: Icons.schedule_rounded,
                        label: '$openingHours – $closingHours',
                        bg: badgeBg,
                        fg: badgeFg,
                      ),
                      if (phone.isNotEmpty)
                        _MetaChip(
                          icon: Icons.phone_outlined,
                          label: phone,
                          bg: badgeBg,
                          fg: badgeFg,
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

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  const _MetaChip({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final String? category;

  const _ImageCarousel({required this.imageUrls, this.category});

  @override
  State<_ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<_ImageCarousel> {
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: widget.imageUrls.length,
          onPageChanged: (index) => setState(() => _currentPage = index),
          itemBuilder: (_, index) => SmartImage(
            url: widget.imageUrls[index],
            category: widget.category,
          ),
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.imageUrls.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentPage == index ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: _currentPage == index
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
