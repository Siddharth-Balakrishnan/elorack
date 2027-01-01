import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_typography.dart';

class StudioOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Color? color;
  final String? badge;
  final bool enabled;

  const StudioOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.color,
    this.badge,
    this.enabled = true,
  });
}

/// Unified Obsidian Studio themed selection bottom sheet.
///
/// Replaces generic detached Material dropdowns with an anchored, accessible,
/// scrollable sheet supporting optional search, icons, descriptions, badges,
/// and keyboard insets on narrow Android screens.
class StudioSelectSheet<T> extends StatefulWidget {
  final String title;
  final String? subtitle;
  final List<StudioOption<T>> options;
  final T? selectedValue;
  final bool searchable;
  final String searchHint;
  final String? footerActionLabel;
  final VoidCallback? onFooterAction;

  const StudioSelectSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.options,
    this.selectedValue,
    this.searchable = false,
    this.searchHint = 'Filter options...',
    this.footerActionLabel,
    this.onFooterAction,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    required List<StudioOption<T>> options,
    T? selectedValue,
    bool? searchable,
    String searchHint = 'Filter options...',
    String? footerActionLabel,
    VoidCallback? onFooterAction,
  }) {
    final enableSearch = searchable ?? options.length > 6;
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StudioSelectSheet<T>(
        title: title,
        subtitle: subtitle,
        options: options,
        selectedValue: selectedValue,
        searchable: enableSearch,
        searchHint: searchHint,
        footerActionLabel: footerActionLabel,
        onFooterAction: onFooterAction,
      ),
    );
  }

  @override
  State<StudioSelectSheet<T>> createState() => _StudioSelectSheetState<T>();
}

class _StudioSelectSheetState<T> extends State<StudioSelectSheet<T>> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options.where((o) {
            return o.label.toLowerCase().contains(q) ||
                (o.subtitle?.toLowerCase().contains(q) ?? false) ||
                (o.badge?.toLowerCase().contains(q) ?? false);
          }).toList();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.78,
      ),
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: ObsidianColors.outline),
          left: BorderSide(color: ObsidianColors.outline),
          right: BorderSide(color: ObsidianColors.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 12, 18, 14 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                widget.title,
                style: ObsidianTypography.sans(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  widget.subtitle!,
                  style: ObsidianTypography.sans(
                    fontSize: 12.5,
                    color: ObsidianColors.textMuted,
                  ),
                ),
              ],
              if (widget.searchable) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: widget.searchHint,
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: q.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No matching options',
                          textAlign: TextAlign.center,
                          style: ObsidianTypography.sans(
                            fontSize: 13.5,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final opt = filtered[idx];
                          final isSelected = opt.value == widget.selectedValue;
                          final accent = opt.color ?? ObsidianColors.sage;

                          return Semantics(
                            selected: isSelected,
                            button: true,
                            enabled: opt.enabled,
                            label: opt.label,
                            child: Material(
                              color: isSelected
                                  ? ObsidianColors.sageTint
                                  : ObsidianColors.surfaceSecondary,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: opt.enabled
                                    ? () => Navigator.pop(context, opt.value)
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? ObsidianColors.sageBorder
                                          : ObsidianColors.outlineSubtle,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      if (opt.icon != null) ...[
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: accent.withValues(
                                              alpha: opt.enabled ? 0.14 : 0.06,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            opt.icon,
                                            size: 18,
                                            color: opt.enabled
                                                ? accent
                                                : ObsidianColors.textMuted,
                                          ),
                                        ),
                                        const SizedBox(width: 11),
                                      ],
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    opt.label,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style:
                                                        ObsidianTypography.sans(
                                                      fontSize: 14.5,
                                                      fontWeight: isSelected
                                                          ? FontWeight.w700
                                                          : FontWeight.w600,
                                                      color: opt.enabled
                                                          ? ObsidianColors
                                                              .textPrimary
                                                          : ObsidianColors
                                                              .textMuted,
                                                    ),
                                                  ),
                                                ),
                                                if (opt.badge != null) ...[
                                                  const SizedBox(width: 7),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: accent.withValues(
                                                        alpha: 0.15,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        999,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      opt.badge!,
                                                      style: ObsidianTypography
                                                          .mono(
                                                        fontSize: 10,
                                                        color: accent,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (opt.subtitle != null) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                opt.subtitle!,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: ObsidianTypography.sans(
                                                  fontSize: 12,
                                                  color: ObsidianColors
                                                      .textSecondary,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        isSelected
                                            ? Icons.check_circle_rounded
                                            : Icons.circle_outlined,
                                        size: 20,
                                        color: isSelected
                                            ? ObsidianColors.sage
                                            : ObsidianColors.outlineStrong,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (widget.footerActionLabel != null &&
                  widget.onFooterAction != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onFooterAction?.call();
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(widget.footerActionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Obsidian Studio form selector trigger styled identically to text inputs and
/// opening a clean themed bottom sheet instead of a detached popup menu.
class StudioSelectField<T> extends StatelessWidget {
  final String? label;
  final String sheetTitle;
  final String? sheetSubtitle;
  final String placeholder;
  final List<StudioOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final IconData? prefixIcon;
  final bool? searchable;
  final String? footerActionLabel;
  final VoidCallback? onFooterAction;
  final bool enabled;

  const StudioSelectField({
    super.key,
    this.label,
    required this.sheetTitle,
    this.sheetSubtitle,
    this.placeholder = 'Select...',
    required this.options,
    required this.value,
    required this.onChanged,
    this.prefixIcon,
    this.searchable,
    this.footerActionLabel,
    this.onFooterAction,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    StudioOption<T>? selected;
    for (final o in options) {
      if (o.value == value) {
        selected = o;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: ObsidianTypography.sans(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: ObsidianColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Material(
          color: ObsidianColors.surfaceSecondary,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled
                ? () async {
                    final picked = await StudioSelectSheet.show<T>(
                      context,
                      title: sheetTitle,
                      subtitle: sheetSubtitle,
                      options: options,
                      selectedValue: value,
                      searchable: searchable,
                      footerActionLabel: footerActionLabel,
                      onFooterAction: onFooterAction,
                    );
                    if (picked != null) {
                      onChanged(picked);
                    }
                  }
                : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ObsidianColors.outline),
              ),
              child: Row(
                children: [
                  if (selected?.icon != null || prefixIcon != null) ...[
                    Icon(
                      selected?.icon ?? prefixIcon,
                      size: 19,
                      color: selected?.color ?? ObsidianColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selected?.label ?? placeholder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.sans(
                            fontSize: 14.5,
                            fontWeight: selected != null
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selected != null
                                ? ObsidianColors.textPrimary
                                : ObsidianColors.textMuted,
                          ),
                        ),
                        if (selected?.subtitle != null)
                          Text(
                            selected!.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.mono(
                              fontSize: 10.5,
                              color: ObsidianColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.unfold_more_rounded,
                    size: 19,
                    color: ObsidianColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact inline chip selector for short option sets (e.g., units, priority,
/// status) so users never deal with detached floating dropdown popups.
class StudioChipSelector<T> extends StatelessWidget {
  final List<StudioOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool mono;

  const StudioChipSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: options.map((opt) {
        final selected = opt.value == value;
        final accent = opt.color ?? ObsidianColors.sage;
        return Semantics(
          selected: selected,
          button: true,
          label: opt.label,
          child: Material(
            color: selected
                ? accent.withValues(alpha: 0.18)
                : ObsidianColors.surfaceSecondary,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: opt.enabled ? () => onChanged(opt.value) : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: selected
                        ? accent.withValues(alpha: 0.65)
                        : ObsidianColors.outline,
                    width: selected ? 1.2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (opt.icon != null) ...[
                      Icon(
                        opt.icon,
                        size: 14,
                        color: selected ? accent : ObsidianColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      opt.label,
                      style: mono
                          ? ObsidianTypography.mono(
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? accent
                                  : ObsidianColors.textSecondary,
                            )
                          : ObsidianTypography.sans(
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? accent
                                  : ObsidianColors.textSecondary,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Obsidian Studio confirmation dialog with clear hierarchy and destructive styling.
class StudioConfirmDialog extends StatelessWidget {
  final String title;
  final String? message;
  final Widget? body;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final IconData? icon;

  const StudioConfirmDialog({
    super.key,
    required this.title,
    this.message,
    this.body,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.destructive = false,
    this.icon,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    String? message,
    Widget? body,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool destructive = false,
    IconData? icon,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (_) => StudioConfirmDialog(
        title: title,
        message: message,
        body: body,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
        icon: icon,
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final accent = destructive ? ObsidianColors.coral : ObsidianColors.sage;
    return Dialog(
      backgroundColor: ObsidianColors.surfacePrimary,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: ObsidianColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 19, color: accent),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: ObsidianTypography.sans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (message != null) ...[
              const SizedBox(height: 12),
              Text(
                message!,
                style: ObsidianTypography.sans(
                  fontSize: 13.5,
                  color: ObsidianColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            if (body != null) ...[
              const SizedBox(height: 12),
              body!,
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(cancelLabel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: destructive
                        ? ElevatedButton.styleFrom(
                            backgroundColor: ObsidianColors.coralTint,
                            foregroundColor: ObsidianColors.coral,
                            side: const BorderSide(
                              color: Color(0xFF6E3B31),
                            ),
                          )
                        : null,
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
