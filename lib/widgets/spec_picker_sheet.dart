import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../models/spec_field.dart';
import '../services/spec_dictionary_service.dart';

/// Multi-select searchable specification key picker (R03 §8.4).
///
/// Prioritises category-relevant keys while letting users search all
/// canonical keys or add an unrestricted custom key.
class SpecPickerSheet extends StatefulWidget {
  final String? categoryName;
  final Set<String> existingKeys;

  const SpecPickerSheet({
    super.key,
    this.categoryName,
    this.existingKeys = const {},
  });

  static Future<List<String>?> show(
    BuildContext context, {
    String? categoryName,
    Set<String> existingKeys = const {},
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SpecPickerSheet(
        categoryName: categoryName,
        existingKeys: existingKeys,
      ),
    );
  }

  @override
  State<SpecPickerSheet> createState() => _SpecPickerSheetState();
}

class _SpecPickerSheetState extends State<SpecPickerSheet> {
  final _searchCtrl = TextEditingController();
  final Set<String> _selected = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCustomPrompt(String initial) async {
    final customKey = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomSpecEditorSheet(initialName: initial),
    );
    if (!mounted || customKey == null || customKey.isEmpty) return;
    Navigator.pop(context, [customKey]);
  }

  @override
  Widget build(BuildContext context) {
    final dict = SpecDictionaryService.instance;
    final q = _searchCtrl.text.trim();
    final matches = dict.search(q, categoryName: widget.categoryName);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Specifications',
                      style: ObsidianTypography.sans(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${dict.all.length} keys',
                    style: ObsidianTypography.mono(
                      fontSize: 11,
                      color: ObsidianColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search specifications...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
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
              const SizedBox(height: 8),
              Material(
                color: ObsidianColors.sandTint,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _addCustomPrompt(q),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 18,
                          color: ObsidianColors.sand,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            q.isEmpty
                                ? 'Add custom specification'
                                : 'Add "$q" as custom specification',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.sans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.sand,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: matches.length,
                  itemBuilder: (_, idx) {
                    final SpecDefinition def = matches[idx];
                    final alreadyAdded = widget.existingKeys.any(
                      (k) => dict.canonicalLabel(k).toLowerCase() ==
                          def.label.toLowerCase(),
                    );
                    final isRec = widget.categoryName != null &&
                        def.recommendedFor(widget.categoryName!);
                    final checked = _selected.contains(def.label);

                    return Material(
                      type: MaterialType.transparency,
                      child: CheckboxListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                        value: checked || alreadyAdded,
                        activeColor: ObsidianColors.sagePill,
                        checkColor: ObsidianColors.textInverse,
                        enabled: !alreadyAdded,
                        onChanged: alreadyAdded
                            ? null
                            : (v) {
                                setState(() {
                                  if (v == true) {
                                    _selected.add(def.label);
                                  } else {
                                    _selected.remove(def.label);
                                  }
                                });
                              },
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                def.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ObsidianTypography.sans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: alreadyAdded
                                      ? ObsidianColors.textMuted
                                      : ObsidianColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isRec && !alreadyAdded) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: ObsidianColors.sageTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Rec',
                                  style: ObsidianTypography.mono(
                                    fontSize: 9,
                                    color: ObsidianColors.sage,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          alreadyAdded
                              ? 'Already added'
                              : '${def.group} · ${_typeHint(def)}',
                          style: ObsidianTypography.mono(
                            fontSize: 10.5,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, _selected.toList()),
                  child: Text(
                    _selected.isEmpty
                        ? 'Select Specifications'
                        : 'Add ${_selected.length} Specification${_selected.length == 1 ? '' : 's'}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _typeHint(SpecDefinition d) {
    switch (d.type) {
      case SpecValueType.integer:
        return 'integer';
      case SpecValueType.decimal:
        return 'decimal';
      case SpecValueType.numberUnit:
        return 'number (${d.units.take(3).join('/')})';
      case SpecValueType.rangeUnit:
        return 'range (${d.units.take(2).join('/')})';
      case SpecValueType.singleSelect:
        return 'single choice';
      case SpecValueType.multiSelect:
        return 'multi-select';
      case SpecValueType.boolean:
        return 'yes / no';
      case SpecValueType.text:
        return 'text';
    }
  }
}

/// Dedicated StatefulWidget sheet for entering a custom specification name.
/// Owns and disposes its TextEditingController & FocusNode cleanly in
/// State.dispose(), avoiding the '_dependents.isEmpty' route-exit assertion.
class _CustomSpecEditorSheet extends StatefulWidget {
  final String initialName;

  const _CustomSpecEditorSheet({this.initialName = ''});

  @override
  State<_CustomSpecEditorSheet> createState() => _CustomSpecEditorSheetState();
}

class _CustomSpecEditorSheetState extends State<_CustomSpecEditorSheet> {
  late final TextEditingController _ctrl;
  late final FocusNode _focusNode;
  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitting) return;
    final clean = _ctrl.text.trim();
    if (clean.isEmpty) {
      setState(() => _errorText = 'Enter a specification name.');
      return;
    }
    _submitting = true;
    Navigator.of(context).pop(clean);
  }

  void _cancel() {
    if (_submitting) return;
    _submitting = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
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
          padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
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
                'Custom Specification',
                style: ObsidianTypography.sans(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Add a parameter not listed in the built-in dictionary.',
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  color: ObsidianColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _ctrl,
                focusNode: _focusNode,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Specification Name',
                  hintText: 'e.g. ESD Rating, PCB Thickness',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _cancel,
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _submit,
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
