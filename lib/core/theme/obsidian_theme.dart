import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'obsidian_colors.dart';
import 'obsidian_tokens.dart';
import 'obsidian_typography.dart';

class ObsidianTheme {
  ObsidianTheme._();

  static ThemeData get darkTheme {
    final textTheme = ObsidianTypography.buildTextTheme();

    final enabledBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ObsidianTokens.rInput),
      borderSide: const BorderSide(color: ObsidianColors.outline, width: 1),
    );

    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ObsidianTokens.rInput),
      borderSide: const BorderSide(color: ObsidianColors.sage, width: 1.3),
    );

    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(ObsidianTokens.rInput),
      borderSide: const BorderSide(color: ObsidianColors.coral, width: 1.2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: ObsidianTypography.sansFamily,
      scaffoldBackgroundColor: ObsidianColors.canvas,
      canvasColor: ObsidianColors.canvas,
      primaryColor: ObsidianColors.sageFill,
      splashColor: ObsidianColors.sand.withValues(alpha: 0.08),
      highlightColor: ObsidianColors.sand.withValues(alpha: 0.04),
      colorScheme: const ColorScheme.dark(
        primary: ObsidianColors.sage,
        onPrimary: ObsidianColors.textInverse,
        secondary: ObsidianColors.sand,
        onSecondary: ObsidianColors.textInverse,
        surface: ObsidianColors.surfacePrimary,
        onSurface: ObsidianColors.textPrimary,
        surfaceContainerHighest: ObsidianColors.surfaceSecondary,
        outline: ObsidianColors.outline,
        outlineVariant: ObsidianColors.outlineSubtle,
        error: ObsidianColors.coral,
        onError: ObsidianColors.textInverse,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: ObsidianColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: ObsidianTypography.sans(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: ObsidianColors.textPrimary,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(
          color: ObsidianColors.textPrimary,
          size: 21,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ObsidianColors.surfaceSecondary,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: enabledBorder,
        enabledBorder: enabledBorder,
        disabledBorder: enabledBorder,
        focusedBorder: focusedBorder,
        errorBorder: errorBorder,
        focusedErrorBorder: errorBorder,
        labelStyle: ObsidianTypography.sans(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: ObsidianColors.textSecondary,
        ),
        floatingLabelStyle: ObsidianTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ObsidianColors.sage,
        ),
        hintStyle: ObsidianTypography.sans(
          fontSize: 13.5,
          color: ObsidianColors.textMuted,
        ),
        prefixIconColor: ObsidianColors.textSecondary,
        suffixIconColor: ObsidianColors.textSecondary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ObsidianColors.textPrimary;
          }
          return ObsidianColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ObsidianColors.sagePill;
          }
          return ObsidianColors.surfaceElevated;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return ObsidianColors.outline;
        }),
        trackOutlineWidth: WidgetStateProperty.all(1),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ObsidianColors.sageFill,
          foregroundColor: ObsidianColors.textPrimary,
          disabledBackgroundColor: ObsidianColors.surfaceElevated,
          disabledForegroundColor: ObsidianColors.textMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ObsidianTokens.rPill),
          ),
          textStyle: ObsidianTypography.sans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: ObsidianColors.surfacePrimary,
          foregroundColor: ObsidianColors.textPrimary,
          side: const BorderSide(color: ObsidianColors.outline, width: 1),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ObsidianTokens.rPill),
          ),
          textStyle: ObsidianTypography.sans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ObsidianColors.sage,
          textStyle: ObsidianTypography.sans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ObsidianColors.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: ObsidianColors.outline, width: 1),
        ),
        titleTextStyle: ObsidianTypography.sans(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: ObsidianColors.textPrimary,
        ),
        contentTextStyle: ObsidianTypography.sans(
          fontSize: 13.5,
          color: ObsidianColors.textSecondary,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ObsidianColors.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ObsidianColors.surfaceSecondary,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: ObsidianColors.outline, width: 1),
        ),
        textStyle: ObsidianTypography.sans(
          fontSize: 13.5,
          color: ObsidianColors.textPrimary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ObsidianColors.surfaceElevated,
        contentTextStyle: ObsidianTypography.sans(
          fontSize: 13,
          color: ObsidianColors.textPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ObsidianColors.outline, width: 1),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ObsidianColors.sage,
        inactiveTrackColor: ObsidianColors.surfaceElevated,
        thumbColor: ObsidianColors.sand,
        overlayColor: ObsidianColors.sage.withValues(alpha: 0.16),
        trackHeight: 4,
      ),
      dividerTheme: const DividerThemeData(
        color: ObsidianColors.outlineSubtle,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ObsidianColors.surfaceSecondary,
        side: const BorderSide(color: ObsidianColors.outline, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: ObsidianTypography.sans(
          fontSize: 12,
          color: ObsidianColors.textPrimary,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: ObsidianColors.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: ObsidianColors.surfaceSecondary,
        headerForegroundColor: ObsidianColors.textPrimary,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ObsidianColors.textInverse;
          }
          return ObsidianColors.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ObsidianColors.sage;
          }
          return Colors.transparent;
        }),
      ),
    );
  }
}
