import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_tokens.dart';
import '../theme/obsidian_typography.dart';

enum StudioFeedbackKind { success, info, warning, error }

/// Shared Obsidian Studio notification banner shown via [ScaffoldMessenger].
///
/// Positioned cleanly above the floating navigation dock with restrained
/// semantic accents, crisp iconography, readable typography, and optional
/// inline action button.
class StudioFeedback {
  StudioFeedback._();

  static void show(
    BuildContext context,
    String message, {
    StudioFeedbackKind kind = StudioFeedbackKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
    bool aboveDock = true,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();

    final style = _styleFor(kind);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = aboveDock
        ? ObsidianTokens.dockClearance + 10 + bottomPadding
        : 16 + bottomPadding;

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
    bool aboveDock = true,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.success,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
      );

  static void info(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool aboveDock = true,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.info,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
      );

  static void warning(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool aboveDock = true,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.warning,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
      );

  static void error(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    bool aboveDock = true,
  }) =>
      show(
        context,
        message,
        kind: StudioFeedbackKind.error,
        actionLabel: actionLabel,
        onAction: onAction,
        aboveDock: aboveDock,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
