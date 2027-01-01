import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../core/theme/obsidian_typography.dart';
import '../../../core/widgets/stock_indicator.dart';
import '../../../core/widgets/studio_doodles.dart';
import '../../../models/workbench_layout.dart';

/// Renders a data-backed Vault workbench annotation according to its type.
class WorkbenchAnnotationWidget extends StatelessWidget {
  final WorkbenchAnnotation annotation;
  final bool isArrangeMode;
  final VoidCallback onTap;

  const WorkbenchAnnotationWidget({
    super.key,
    required this.annotation,
    required this.isArrangeMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget body;
    switch (annotation.type) {
      case AnnotationType.stickyNote:
        body = Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.rotate(
              angle: annotation.rotation,
              child: Container(
                constraints: const BoxConstraints(minWidth: 96, maxWidth: 138),
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                decoration: BoxDecoration(
                  color: ObsidianColors.stickyYellow,
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.36),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  annotation.text,
                  textAlign: TextAlign.center,
                  style: ObsidianTypography.hand(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: ObsidianColors.stickyInk,
                    height: 0.96,
                  ),
                ),
              ),
            ),
            // Tape detail centered at top
            Positioned(
              top: -6,
              left: 34,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: -0.05,
                  child: Container(
                    width: 34,
                    height: 14,
                    decoration: BoxDecoration(
                      color: ObsidianColors.tape.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              right: -20,
              top: -6,
              child: SparkStrokes(size: 18),
            ),
          ],
        );
        break;
      case AnnotationType.warningSticker:
        body = Stack(
          clipBehavior: Clip.none,
          children: [
            WarningStickerBadge(
              text: annotation.text,
              rotation: annotation.rotation,
            ),
            const Positioned(
              right: -18,
              top: -12,
              child: SparkStrokes(size: 18),
            ),
          ],
        );
        break;
      case AnnotationType.testedBadge:
        body = Transform.rotate(
          angle: annotation.rotation,
          child: TestLedPill(label: annotation.text),
        );
        break;
      case AnnotationType.generalNote:
        body = Transform.rotate(
          angle: annotation.rotation,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: ObsidianColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isArrangeMode
                    ? ObsidianColors.sand
                    : ObsidianColors.outline,
                width: 1,
              ),
            ),
            child: Text(
              annotation.text,
              style: ObsidianTypography.sans(
                fontSize: 11.5,
                color: ObsidianColors.textSecondary,
              ),
            ),
          ),
        );
        break;
    }

    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: isArrangeMode
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: ObsidianColors.sand.withValues(alpha: 0.7),
                  width: 1,
                ),
              )
            : const BoxDecoration(),
        child: body,
      ),
    );
  }
}
