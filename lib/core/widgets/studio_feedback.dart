import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_typography.dart';

enum StudioFeedbackKind { success, info, warning, error }

/// Shared Obsidian Studio organic workbench-sticker notification banner (R03.2.5).
///
/// Uses route-aware bottom positioning:
/// - Root shell tabs (`/`, `/projects`, `/scan`, `/settings`): sits above the dock.
/// - Sub-screens without a navigation dock: sits cleanly above bottom safe area
///   and respects keyboard insets (`viewInsets.bottom`).
class StudioFeedback {
  StudioFeedback._();

  static const _dockRoutes = {'/', '/projects', '/scan', '/settings'};

  static bool _isDockVisible(BuildContext context) {
    try {
      final loc = GoRouterState.of(context).matchedLocation;
      return _dockRoutes.contains(loc);
    } catch (_) {
      return false;
    }
  }

  static void show(
    BuildContext context,
    String message, {
    StudioFeedbackKind kind = StudioFeedbackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
    bool? aboveDock,
    double extraBottomOffset = 0,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();

    final style = _styleFor(kind);
    final hasDock = aboveDock ?? _isDockVisible(context);
    final mq = MediaQuery.of(context);
    final keyboardInset = mq.viewInsets.bottom;

    // Flutter's Scaffold already positions floating SnackBars ABOVE its own
    // bottomNavigationBar (StudioNavigationDock) and SafeArea/viewInsets!
    // Previously adding ObsidianTokens.dockClearance here double-counted the
    // dock height and floated notifications far above the dock.
    final double bottomMargin;
    if (keyboardInset > 0) {
      bottomMargin = 10 + extraBottomOffset;
    } else if (hasDock) {
      bottomMargin = 10 + extraBottomOffset;
    } else {
      bottomMargin = 12 + extraBottomOffset;
    }

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        duration: duration ??
            Duration(
              milliseconds:
                  kind == StudioFeedbackKind.error || actionLabel != null
                      ? 4200
                      : 2800,
            ),
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
        content: _StudioFeedbackCard(
          message: message,
          icon: style.icon,
          accent: style.accent,
          background: style.bg,
          border: style.border,
          actionLabel: actionLabel,
          onAction: actionLabel != null
              ? () {
                  messenger.hideCurrentSnackBar();
                  onAction?.call();
                }
              : null,
        ),
      ),
    );
  }

  static void success(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool? aboveDock,
    double extraBottomOffset = 0,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.success,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
        extraBottomOffset: extraBottomOffset,
      );

  static void info(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool? aboveDock,
    double extraBottomOffset = 0,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.info,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
        extraBottomOffset: extraBottomOffset,
      );

  static void warning(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool? aboveDock,
    double extraBottomOffset = 0,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.warning,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
        extraBottomOffset: extraBottomOffset,
      );

  static void error(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool? aboveDock,
    double extraBottomOffset = 0,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.error,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
        extraBottomOffset: extraBottomOffset,
      );

  static _FeedbackStyle _styleFor(StudioFeedbackKind kind) {
    switch (kind) {
      case StudioFeedbackKind.success:
        return const _FeedbackStyle(
          icon: Icons.check_circle_rounded,
          accent: ObsidianColors.sage,
          bg: Color(0xFF1F271D),
          border: ObsidianColors.sageBorder,
        );
      case StudioFeedbackKind.info:
        return const _FeedbackStyle(
          icon: Icons.info_outline_rounded,
          accent: ObsidianColors.sand,
          bg: ObsidianColors.surfaceElevated,
          border: ObsidianColors.outlineStrong,
        );
      case StudioFeedbackKind.warning:
        return const _FeedbackStyle(
          icon: Icons.warning_amber_rounded,
          accent: ObsidianColors.amber,
          bg: Color(0xFF2B2216),
          border: Color(0xFF6B502C),
        );
      case StudioFeedbackKind.error:
        return const _FeedbackStyle(
          icon: Icons.error_outline_rounded,
          accent: ObsidianColors.coral,
          bg: Color(0xFF2E1C19),
          border: Color(0xFF6E3B31),
        );
    }
  }
}

class _FeedbackStyle {
  final IconData icon;
  final Color accent;
  final Color bg;
  final Color border;

  const _FeedbackStyle({
    required this.icon,
    required this.accent,
    required this.bg,
    required this.border,
  });
}

/// Subtle hand-cut organic workbench sticker silhouette — restrained wavy
/// edges and asymmetric corners that harmonize with [OrganicSurface].
class _OrganicFeedbackPainter extends CustomPainter {
  final Color fill;
  final Color border;

  const _OrganicFeedbackPainter({
    required this.fill,
    required this.border,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(14, 1.8)
      ..quadraticBezierTo(w * 0.28, 0.2, w * 0.52, 2.0)
      ..quadraticBezierTo(w * 0.78, 3.1, w - 16, 1.2)
      ..quadraticBezierTo(w - 2.2, 2.0, w - 1.4, 15)
      ..quadraticBezierTo(w + 0.2, h * 0.52, w - 2.2, h - 14)
      ..quadraticBezierTo(w - 3.5, h - 2.0, w - 17, h - 1.5)
      ..quadraticBezierTo(w * 0.68, h - 0.1, w * 0.44, h - 2.4)
      ..quadraticBezierTo(w * 0.20, h - 3.2, 16, h - 1.2)
      ..quadraticBezierTo(2.4, h - 2.0, 1.4, h - 16)
      ..quadraticBezierTo(0.0, h * 0.48, 2.0, 14)
      ..quadraticBezierTo(3.2, 2.6, 14, 1.8)
      ..close();

    canvas.drawShadow(
      path,
      Colors.black.withValues(alpha: 0.44),
      12,
      false,
    );
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
  }

  @override
  bool shouldRepaint(covariant _OrganicFeedbackPainter old) =>
      old.fill != fill || old.border != border;
}

class _StudioFeedbackCard extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color accent;
  final Color background;
  final Color border;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StudioFeedbackCard({
    required this.message,
    required this.icon,
    required this.accent,
    required this.background,
    required this.border,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: message,
      child: CustomPaint(
        painter: _OrganicFeedbackPainter(
          fill: background,
          border: border,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(8),
                    bottomLeft: Radius.circular(8),
                    bottomRight: Radius.circular(11),
                  ),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  message,
                  style: ObsidianTypography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: ObsidianColors.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    actionLabel!,
                    style: ObsidianTypography.sans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Public preview widget for screenshot/regression verification of feedback styles.
class StudioFeedbackBanner extends StatelessWidget {
  final String message;
  final StudioFeedbackKind kind;
  final String? actionLabel;

  const StudioFeedbackBanner({
    super.key,
    required this.message,
    required this.kind,
    this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final s = StudioFeedback._styleFor(kind);
    return _StudioFeedbackCard(
      message: message,
      icon: s.icon,
      accent: s.accent,
      background: s.bg,
      border: s.border,
      actionLabel: actionLabel,
      onAction: actionLabel != null ? () {} : null,
    );
  }
}
