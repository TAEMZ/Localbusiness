import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Printable editorial QR Counter Poster sheet for business owners.
class BusinessQrSheet extends StatelessWidget {
  final String businessId;
  final String businessName;
  final String category;
  final String city;

  const BusinessQrSheet({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.category,
    required this.city,
  });

  static void show(
    BuildContext context, {
    required String businessId,
    required String businessName,
    required String category,
    required String city,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => BusinessQrSheet(
        businessId: businessId,
        businessName: businessName,
        category: category,
        city: city,
      ),
    );
  }

  String get _payload => 'addisguide://business/$businessId';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        24 + MediaQuery.of(context).viewPadding.bottom,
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F5F2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE4E0D8)),
            ),
            child: Column(
              children: [
                const BrandWordmark(
                  markSize: 22,
                  fontSize: 16,
                  color: Color(0xFF141413),
                  accentColor: Color(0xFF9A5A2B),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE4E0D8)),
                  ),
                  child: QrImageView(
                    data: _payload,
                    version: QrVersions.auto,
                    size: 184,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF141413),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF141413),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  businessName,
                  textAlign: TextAlign.center,
                  style: AppTypography.display(
                    context,
                    size: 21,
                    color: const Color(0xFF141413),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (category.isNotEmpty) category,
                    if (city.isNotEmpty) city,
                  ].join(' · '),
                  style: textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF57534E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Scan to view menu, hours & leave a review',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF57534E),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _payload));
                      if (!context.mounted) return;
                      Sonner.success(
                        context,
                        'Listing link copied',
                        description: _payload,
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Copy Link'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Share.share(
                        'Find $businessName on Addis Guide — view menu, hours, and leave a review: $_payload',
                        subject: businessName,
                      );
                    },
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Share'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
