import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/theme/app_theme.dart';

enum SonnerVariant { success, error, warning, info }

/// Sonner-style floating toast notification system with spring entrance,
/// swipe-to-dismiss, optional action button, and clean light/dark parity.
class Sonner {
  Sonner._();

  static OverlayEntry? _activeEntry;

  static void success(
    BuildContext context,
    String title, {
    String? description,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      _show(
        context,
        title: title,
        description: description,
        variant: SonnerVariant.success,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: const Duration(seconds: 3),
      );

  static void info(
    BuildContext context,
    String title, {
    String? description,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      _show(
        context,
        title: title,
        description: description,
        variant: SonnerVariant.info,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: const Duration(seconds: 3),
      );

  static void warning(
    BuildContext context,
    String title, {
    String? description,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      _show(
        context,
        title: title,
        description: description,
        variant: SonnerVariant.warning,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: const Duration(seconds: 4),
      );

  /// Error toasts stay visible longer and can always be dismissed manually.
  static void error(
    BuildContext context,
    String title, {
    String? description,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      _show(
        context,
        title: title,
        description: description,
        variant: SonnerVariant.error,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: const Duration(seconds: 6),
      );

  static void _show(
    BuildContext context, {
    required String title,
    String? description,
    required SonnerVariant variant,
    String? actionLabel,
    VoidCallback? onAction,
    required Duration duration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _activeEntry?.remove();
    _activeEntry = null;

    if (variant == SonnerVariant.success) {
      HapticFeedback.lightImpact();
    } else if (variant == SonnerVariant.error) {
      HapticFeedback.mediumImpact();
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _SonnerToastView(
        title: title,
        description: description,
        variant: variant,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismiss: () {
          if (_activeEntry == entry) {
            entry.remove();
            _activeEntry = null;
          }
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  /// Sleek editorial confirmation bottom sheet for approvals, flags, and deletions.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
  }) async {
    final scheme = Theme.of(context).colorScheme;
    final result = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      backgroundColor: scheme.surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          24 + MediaQuery.of(ctx).viewPadding.bottom,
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
            const SizedBox(height: 20),
            Row(
              children: [
                Icon(
                  isDestructive
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  color: isDestructive
                      ? scheme.error
                      : AppColors.accentOf(ctx),
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.display(ctx, size: 21),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(cancelLabel),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isDestructive ? scheme.error : scheme.primary,
                        foregroundColor:
                            isDestructive ? Colors.white : scheme.onPrimary,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(confirmLabel),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return result == true;
  }
}

class _SonnerToastView extends StatefulWidget {
  final String title;
  final String? description;
  final SonnerVariant variant;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  const _SonnerToastView({
    required this.title,
    this.description,
    required this.variant,
    required this.duration,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  @override
  State<_SonnerToastView> createState() => _SonnerToastViewState();
}

class _SonnerToastViewState extends State<_SonnerToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPad = MediaQuery.of(context).viewPadding.top;

    final bg = isDark ? const Color(0xFF1F1E1B) : const Color(0xFFFFFFFF);
    final border = isDark ? const Color(0xFF33312C) : const Color(0xFFE4E0D8);
    final fg = isDark ? const Color(0xFFF4F1EC) : const Color(0xFF141413);
    final muted = isDark ? const Color(0xFFA8A29E) : const Color(0xFF57534E);

    final (icon, iconColor) = switch (widget.variant) {
      SonnerVariant.success => (
          Icons.check_circle_rounded,
          isDark ? AppColors.darkAccent : AppColors.lightAccent,
        ),
      SonnerVariant.error => (
          Icons.error_rounded,
          isDark ? AppColors.darkError : AppColors.lightError,
        ),
      SonnerVariant.warning => (
          Icons.warning_amber_rounded,
          AppColors.ratingStar,
        ),
      SonnerVariant.info => (
          Icons.info_rounded,
          fg,
        ),
    };

    return Positioned(
      top: topPad + 10,
      left: 14,
      right: 14,
      child: Material(
        color: Colors.transparent,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _fade,
            child: Dismissible(
              key: ValueKey('sonner-${widget.title}'),
              direction: DismissDirection.horizontal,
              onDismissed: (_) => widget.onDismiss(),
              child: GestureDetector(
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < -120) _dismiss();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.45 : 0.12,
                        ),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: iconColor),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: fg,
                                letterSpacing: -0.1,
                              ),
                            ),
                            if (widget.description != null &&
                                widget.description!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                widget.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.2,
                                  color: muted,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (widget.actionLabel != null &&
                          widget.onAction != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: isDark
                                ? const Color(0xFF2C2A26)
                                : const Color(0xFFF1EFEA),
                            foregroundColor: fg,
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            widget.onAction?.call();
                            _dismiss();
                          },
                          child: Text(
                            widget.actionLabel!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ] else
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: Icon(Icons.close_rounded, size: 16, color: muted),
                          onPressed: _dismiss,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
