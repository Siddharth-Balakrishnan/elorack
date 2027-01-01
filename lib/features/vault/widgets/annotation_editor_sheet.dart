import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../core/theme/obsidian_typography.dart';
import '../../../models/workbench_layout.dart';
import '../../../providers/workbench_provider.dart';

/// Create / edit / delete bottom sheet for persistent Vault workbench annotations.
class AnnotationEditorSheet extends StatefulWidget {
  final WorkbenchAnnotation? existing;
  final Offset defaultPosition;
  final AnnotationAttachmentType initialAttachType;
  final String? initialAttachId;

  const AnnotationEditorSheet({
    super.key,
    this.existing,
    this.defaultPosition = const Offset(220, 220),
    this.initialAttachType = AnnotationAttachmentType.none,
    this.initialAttachId,
  });

  static Future<void> show(
    BuildContext context, {
    WorkbenchAnnotation? existing,
    Offset defaultPosition = const Offset(220, 220),
    AnnotationAttachmentType initialAttachType = AnnotationAttachmentType.none,
    String? initialAttachId,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AnnotationEditorSheet(
        existing: existing,
        defaultPosition: defaultPosition,
        initialAttachType: initialAttachType,
        initialAttachId: initialAttachId,
      ),
    );
  }

  @override
  State<AnnotationEditorSheet> createState() => _AnnotationEditorSheetState();
}

class _AnnotationEditorSheetState extends State<AnnotationEditorSheet> {
  late AnnotationType _type;
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _type = widget.existing?.type ?? AnnotationType.stickyNote;
    _textController = TextEditingController(text: widget.existing?.text ?? '');
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final wb = context.read<WorkbenchProvider>();
    if (widget.existing != null) {
      await wb.updateAnnotation(
        widget.existing!.copyWith(type: _type, text: text),
      );
    } else {
      await wb.addAnnotation(
        type: _type,
        text: text,
        x: widget.defaultPosition.dx,
        y: widget.defaultPosition.dy,
        rotation: _type == AnnotationType.warningSticker
            ? -0.09
            : _type == AnnotationType.stickyNote
                ? -0.05
                : 0.0,
        attachedType: widget.initialAttachType,
        attachedId: widget.initialAttachId,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    if (widget.existing == null) return;
    await context.read<WorkbenchProvider>().deleteAnnotation(widget.existing!.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEdit = widget.existing != null;

    return Container(
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: ObsidianColors.outline, width: 1),
          left: BorderSide(color: ObsidianColors.outline, width: 1),
          right: BorderSide(color: ObsidianColors.outline, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  Text(
                    isEdit ? 'Edit Annotation' : 'Add Workbench Note',
                    style: ObsidianTypography.sans(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (isEdit)
                    IconButton(
                      onPressed: _delete,
                      tooltip: 'Delete annotation',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: ObsidianColors.coral,
                        size: 20,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AnnotationType.values.map((t) {
                  final selected = _type == t;
                  return ChoiceChip(
                    label: Text(t.label),
                    selected: selected,
                    selectedColor: ObsidianColors.sageTint,
                    backgroundColor: ObsidianColors.surfaceSecondary,
                    side: BorderSide(
                      color: selected
                          ? ObsidianColors.sage
                          : ObsidianColors.outline,
                    ),
                    labelStyle: ObsidianTypography.sans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: selected
                          ? ObsidianColors.sage
                          : ObsidianColors.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _type = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _textController,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: switch (_type) {
                    AnnotationType.stickyNote => 'e.g. Ordered 5 more!',
                    AnnotationType.warningSticker => 'e.g. 3.3V logic only!',
                    AnnotationType.testedBadge => "e.g. Tested Dec '26",
                    AnnotationType.generalNote => 'Write a workbench note...',
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _save,
                  child: Text(isEdit ? 'Save Annotation' : 'Place on Workbench'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
