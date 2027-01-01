import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';

/// Compact segmented stock availability bar matching the approved references.
/// Handles zero total stock safely without division by zero.
class SegmentedStockBar extends StatelessWidget {
  final int available;
  final int total;
  final int segments;
  final double segmentWidth;
  final double segmentHeight;
  final double gap;
  final bool isLowStock;
  final bool isOutOfStock;

  const SegmentedStockBar({
    super.key,
    required this.available,
    required this.total,
    this.segments = 4,
    this.segmentWidth = 8,
    this.segmentHeight = 7,
    this.gap = 3,
    this.isLowStock = false,
    this.isOutOfStock = false,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotal = total <= 0 ? 0 : total;
    final ratio =
        safeTotal == 0 ? 0.0 : (available / safeTotal).clamp(0.0, 1.0);
    final filledCount =
        safeTotal == 0 ? 0 : (ratio * segments).round().clamp(0, segments);

    final Color activeColor;
    if (isOutOfStock || safeTotal == 0) {
      activeColor = ObsidianColors.coral;
    } else if (isLowStock) {
      activeColor = ObsidianColors.amber;
    } else {
      activeColor = ObsidianColors.sage;
    }

    return Semantics(
      label: '$available of $total available',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(segments, (i) {
          final isFilled = i < filledCount;
          return Container(
            width: segmentWidth,
            height: segmentHeight,
            margin: EdgeInsets.only(right: i < segments - 1 ? gap : 0),
            decoration: BoxDecoration(
              color: isFilled ? activeColor : ObsidianColors.segmentEmpty,
              borderRadius: BorderRadius.circular(2.2),
            ),
          );
        }),
      ),
    );
  }
}

/// Slightly tilted physical voltage/note sticker badge (e.g. "3.3V only!").
class WarningStickerBadge extends StatelessWidget {
  final String text;
  final Color color;
  final double rotation;

  const WarningStickerBadge({
    super.key,
    required this.text,
    this.color = ObsidianColors.coralSticker,
    this.rotation = -0.10,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: rotation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Caveat',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ObsidianColors.stickyInk,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

/// Compact dark pill badge with green LED dot (e.g. "● Tested Nov '26").
class TestLedPill extends StatelessWidget {
  final String label;
  final Color ledColor;

  const TestLedPill({
    super.key,
    required this.label,
    this.ledColor = ObsidianColors.ledGreen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceSecondary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ObsidianColors.outline, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: ledColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: ObsidianColors.textPrimary,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
