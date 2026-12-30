import 'package:flutter/material.dart';

/// Displays the official transparent PNG logos for `Telebirr` and `CBE Birr`
/// (from `assets/images/pay_telebirr.png` and `assets/images/pay_cbe_birr.png`)
/// and clean Material symbols for `POS Card` and `Cash Only`.
class PaymentMethodLogo extends StatelessWidget {
  final String method;
  final double size;

  const PaymentMethodLogo({
    super.key,
    required this.method,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    final lower = method.trim().toLowerCase();
    final scheme = Theme.of(context).colorScheme;

    String? assetPath;
    double aspectWidth = size * 2.1;
    if (lower.contains('telebirr')) {
      assetPath = 'assets/images/pay_telebirr.png';
      aspectWidth = size * 2.25;
    } else if (lower.contains('cbe')) {
      assetPath = 'assets/images/pay_cbe_birr.png';
      aspectWidth = size * 1.65;
    }

    if (assetPath != null) {
      return Semantics(
        label: method,
        image: true,
        child: Container(
          height: size + 6,
          width: aspectWidth + 10,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: scheme.outline.withValues(alpha: 0.7),
              width: 0.8,
            ),
          ),
          child: Image.asset(
            assetPath,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
      );
    }

    final IconData icon;
    if (lower.contains('card') || lower.contains('pos')) {
      icon = Icons.credit_card_rounded;
    } else if (lower.contains('cash')) {
      icon = Icons.payments_outlined;
    } else {
      icon = Icons.account_balance_wallet_outlined;
    }

    return Semantics(
      label: method,
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          icon,
          size: size * 0.84,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
