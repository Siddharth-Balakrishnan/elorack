import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_typography.dart';
import 'studio_doodles.dart';

/// Shared EloRack | Obsidian Studio brand header matching all six references.
class StudioHeader extends StatelessWidget {
  final bool showHatch;
  final bool showActions;
  final bool hasAlertDot;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onQuickAddTap;

  const StudioHeader({
    super.key,
    this.showHatch = false,
    this.showActions = true,
    this.hasAlertDot = false,
    this.onNotificationsTap,
    this.onQuickAddTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const EloRackLogoMark(size: 19, color: ObsidianColors.textPrimary),
          const SizedBox(width: 8),
          Text(
            'EloRack',
            style: ObsidianTypography.sans(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: ObsidianColors.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          Container(
            width: 1,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
          ),
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    'Obsidian Studio',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ObsidianTypography.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: ObsidianColors.textSecondary,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                if (showHatch && !showActions) ...[
                  const SizedBox(width: 8),
                  const HeaderHatchStrokes(count: 4, height: 11),
                ],
              ],
            ),
          ),
          if (showHatch && showActions && MediaQuery.sizeOf(context).width >= 400)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: HeaderHatchStrokes(count: 4, height: 10),
            ),
          if (showActions) ...[
            if (onNotificationsTap != null)
              Semantics(
                button: true,
                label: 'Notifications and low stock alerts',
                child: InkWell(
                  onTap: onNotificationsTap,
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          size: 22,
                          color: ObsidianColors.textPrimary,
                        ),
                        if (hasAlertDot)
                          Positioned(
                            right: 6,
                            top: 7,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: ObsidianColors.amber,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: ObsidianColors.canvasTop,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (onQuickAddTap != null) ...[
              const SizedBox(width: 5),
              Semantics(
                button: true,
                label: 'Quick add component or project',
                child: Tooltip(
                  message: 'Quick Add',
                  child: Material(
                    color: ObsidianColors.sand,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      onTap: onQuickAddTap,
                      borderRadius: BorderRadius.circular(11),
                      child: const SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.add_rounded,
                          color: ObsidianColors.textInverse,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Rounded back button + title row used on secondary detail/credits screens.
class StudioSubHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onBack;
  final Widget? trailing;
  final double titleFontSize;
  final Color titleColor;

  const StudioSubHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onBack,
    this.trailing,
    this.titleFontSize = 27,
    this.titleColor = ObsidianColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: 'Back',
            child: Material(
              color: ObsidianColors.surfaceSecondary,
              shape: const CircleBorder(
                side: BorderSide(color: ObsidianColors.outline, width: 1),
              ),
              child: InkWell(
                onTap: onBack,
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: ObsidianColors.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: titleFontSize,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                    letterSpacing: -0.6,
                    height: 1.1,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: ObsidianTypography.sans(
                      fontSize: 13.5,
                      color: ObsidianColors.textSecondary,
                      height: 1.28,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}
