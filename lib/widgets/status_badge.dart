import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color backgroundColor;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const StatusBadge({
    super.key,
    required this.label,
    required this.textColor,
    required this.backgroundColor,
    this.icon,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  });

  factory StatusBadge.stock({
    required int availableQuantity,
    required int lowStockThreshold,
  }) {
    if (availableQuantity <= 0) {
      return const StatusBadge(
        label: 'Out of Stock',
        textColor: AppColors.dangerDark,
        backgroundColor: AppColors.dangerBadge,
        icon: Icons.error_outline_rounded,
      );
    } else if (availableQuantity <= lowStockThreshold) {
      return const StatusBadge(
        label: 'Low Stock',
        textColor: AppColors.warningDark,
        backgroundColor: AppColors.warningBadge,
        icon: Icons.warning_amber_rounded,
      );
    } else {
      return const StatusBadge(
        label: 'In Stock',
        textColor: AppColors.successDark,
        backgroundColor: AppColors.successBadge,
        icon: Icons.check_circle_outline_rounded,
      );
    }
  }

  factory StatusBadge.success(String text, {IconData? icon}) {
    return StatusBadge(
      label: text,
      textColor: AppColors.successDark,
      backgroundColor: AppColors.successBadge,
      icon: icon,
    );
  }

  factory StatusBadge.warning(String text, {IconData? icon}) {
    return StatusBadge(
      label: text,
      textColor: AppColors.warningDark,
      backgroundColor: AppColors.warningBadge,
      icon: icon,
    );
  }

  factory StatusBadge.danger(String text, {IconData? icon}) {
    return StatusBadge(
      label: text,
      textColor: AppColors.dangerDark,
      backgroundColor: AppColors.dangerBadge,
      icon: icon,
    );
  }

  factory StatusBadge.neutral(String text, {IconData? icon}) {
    return StatusBadge(
      label: text,
      textColor: AppColors.textSecondary,
      backgroundColor: AppColors.textTertiary.withValues(alpha: 0.15),
      icon: icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: textColor.withValues(alpha: 0.2),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: textColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

