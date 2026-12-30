import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'filtered_business_page.dart';

class BusinessShortcuts extends StatelessWidget {
  const BusinessShortcuts({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;

    final shortcuts = <(IconData, String, String)>[
      (Icons.restaurant_outlined, localization.restaurant, 'Restaurant'),
      (Icons.local_cafe_outlined, localization.coffee, 'Coffee'),
      (Icons.shopping_bag_outlined, localization.shopping, 'Shopping'),
      (Icons.content_cut_outlined, localization.hairdresser, 'Hairdresser'),
      (Icons.local_bar_outlined, localization.bar, 'Bar'),
      (Icons.delivery_dining_outlined, localization.delivery, 'Delivery'),
      (Icons.fitness_center_outlined, localization.fitness, 'Fitness'),
      (Icons.health_and_safety_outlined, localization.health, 'Health'),
      (Icons.spa_outlined, localization.beauty, 'Beauty'),
      (Icons.theater_comedy_outlined, localization.entertainment, 'Entertainment'),
      (Icons.grid_view_outlined, 'Other', 'Other'),
    ];

    return SizedBox(
      height: 44,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: shortcuts.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final (icon, label, key) = shortcuts[index];
            return Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FilteredBusinessPage(
                        category: key,
                        isCustomCategory: key == 'Other',
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 17, color: scheme.primary),
                      const SizedBox(width: 7),
                      Text(
                        label,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
