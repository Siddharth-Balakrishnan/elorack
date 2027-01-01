import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../core/widgets/studio_selectors.dart';
import '../models/spec_field.dart';
import '../services/spec_dictionary_service.dart';

/// Type-aware modal editor for any canonical or custom specification value (R03 §8.3–8.5).
///
/// Always serialises back to a clean, lossless human-readable string so older
/// backups and CSV exports stay 100% compatible.
class SpecValueEditorSheet extends StatefulWidget {
  final String specKey;
  final String initialValue;

  const SpecValueEditorSheet({
    super.key,
    required this.specKey,
    this.initialValue = '',
  });

  static Future<String?> show(
    BuildContext context, {
    required String specKey,
    String initialValue = '',
  }) {
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SpecValueEditorSheet(
        specKey: specKey,
        initialValue: initialValue,
      ),
    );
  }

  @override
  State<SpecValueEditorSheet> createState() => _SpecValueEditorSheetState();
}

class _SpecValueEditorSheetState extends State<SpecValueEditorSheet> {
  late final SpecDefinition? _def;
  final _textCtrl = TextEditingController();
  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();
  final _customValCtrl = TextEditingController();
  String _selectedUnit = '';
  String _singleVal = '';
  final Set<String> _multiVals = {};
  bool _boolVal = true;

  @override
  void initState() {
    super.initState();
    _def = SpecDictionaryService.instance.lookup(widget.specKey);
    final init = widget.initialValue.trim();

    if (_def == null) {
      _textCtrl.text = init;
      return;
    }

    switch (_def.type) {
      case SpecValueType.numberUnit:
        _selectedUnit = _def.units.isNotEmpty ? _def.units.first : '';
        final m = RegExp(r'^([0-9.,\-]+)\s*(.*)$').firstMatch(init);
        if (m != null) {
          _textCtrl.text = m.group(1) ?? '';
          final u = (m.group(2) ?? '').trim();
          if (u.isNotEmpty && _def.units.contains(u)) _selectedUnit = u;
        } else {
          _textCtrl.text = init;
        }
        break;
      case SpecValueType.rangeUnit:
        _selectedUnit = _def.units.isNotEmpty ? _def.units.first : '';
        final m = RegExp(r'^([\-0-9.]+)\s*(?:to|–|-|~)\s*([\-0-9.]+)\s*(.*)$')
            .firstMatch(init);
        if (m != null) {
          _minCtrl.text = m.group(1) ?? '';
          _maxCtrl.text = m.group(2) ?? '';
          final u = (m.group(3) ?? '').trim();
          if (u.isNotEmpty && _def.units.contains(u)) _selectedUnit = u;
        } else {
          _minCtrl.text = init.replaceAll(RegExp(r'[A-Za-z°%\s]+$'), '');
        }
        break;
      case SpecValueType.singleSelect:
        _singleVal = init;
        break;
      case SpecValueType.multiSelect:
        if (init.isNotEmpty) {
          for (final part in init.split(RegExp(r'[,;/]+'))) {
            final clean = part.trim();
            if (clean.isNotEmpty) _multiVals.add(clean);
          }
        }
        break;
      case SpecValueType.boolean:
        _boolVal = init.toLowerCase() != 'no' && init.toLowerCase() != 'false';
        break;
      case SpecValueType.integer:
      case SpecValueType.decimal:
      case SpecValueType.text:
        _textCtrl.text = init;
        break;
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _customValCtrl.dispose();
    super.dispose();
  }

  String _compose() {
    if (_def == null) return _textCtrl.text.trim();
    switch (_def.type) {
      case SpecValueType.numberUnit:
        final v = _textCtrl.text.trim();
        if (v.isEmpty) return '';
        return '$v $_selectedUnit'.trim();
      case SpecValueType.rangeUnit:
        final lo = _minCtrl.text.trim();
        final hi = _maxCtrl.text.trim();
        if (lo.isEmpty && hi.isEmpty) return '';
        if (hi.isEmpty) return '$lo $_selectedUnit'.trim();
        return '$lo–$hi $_selectedUnit'.trim();
      case SpecValueType.singleSelect:
        return _customValCtrl.text.trim().isNotEmpty
            ? _customValCtrl.text.trim()
            : _singleVal;
      case SpecValueType.multiSelect:
        final list = [..._multiVals];
        if (_customValCtrl.text.trim().isNotEmpty) {
          list.add(_customValCtrl.text.trim());
        }
        return list.join(', ');
      case SpecValueType.boolean:
        return _boolVal ? 'Yes' : 'No';
      case SpecValueType.integer:
      case SpecValueType.decimal:
      case SpecValueType.text:
        return _textCtrl.text.trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final def = _def;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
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
                widget.specKey,
                style: ObsidianTypography.sans(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (def != null)
                Text(
                  def.group,
                  style: ObsidianTypography.mono(
                    fontSize: 11,
                    color: ObsidianColors.textMuted,
                  ),
                ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: _buildEditorBody(def),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, _compose()),
                      child: const Text('Save Value'),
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

  Widget _buildEditorBody(SpecDefinition? def) {
    if (def == null || def.type == SpecValueType.text) {
      return TextField(
        controller: _textCtrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Enter value...'),
      );
    }

    switch (def.type) {
      case SpecValueType.integer:
        return TextField(
          controller: _textCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'e.g. 26'),
        );
      case SpecValueType.decimal:
        return TextField(
          controller: _textCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'e.g. 3.3'),
        );
      case SpecValueType.numberUnit:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _textCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Value'),
            ),
            if (def.units.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Unit',
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ObsidianColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              StudioChipSelector<String>(
                mono: true,
                value: def.units.contains(_selectedUnit)
                    ? _selectedUnit
                    : def.units.first,
                options: def.units
                    .map((u) => StudioOption(value: u, label: u))
                    .toList(),
                onChanged: (v) => setState(() => _selectedUnit = v),
              ),
            ],
          ],
        );
      case SpecValueType.rangeUnit:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Min / Single'),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('–'),
                ),
                Expanded(
                  child: TextField(
                    controller: _maxCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Max (Optional)'),
                  ),
                ),
              ],
            ),
            if (def.units.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Unit',
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ObsidianColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              StudioChipSelector<String>(
                mono: true,
                value: def.units.contains(_selectedUnit)
                    ? _selectedUnit
                    : def.units.first,
                options: def.units
                    .map((u) => StudioOption(value: u, label: u))
                    .toList(),
                onChanged: (v) => setState(() => _selectedUnit = v),
              ),
            ],
          ],
        );
      case SpecValueType.singleSelect:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final v in def.values)
                  ChoiceChip(
                    label: Text(v),
                    selected: _singleVal == v,
                    selectedColor: ObsidianColors.sageTint,
                    backgroundColor: ObsidianColors.surfaceSecondary,
                    side: BorderSide(
                      color: _singleVal == v
                          ? ObsidianColors.sageBorder
                          : ObsidianColors.outline,
                    ),
                    onSelected: (_) => setState(() {
                      _singleVal = v;
                      _customValCtrl.clear();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customValCtrl,
              decoration: const InputDecoration(
                labelText: 'Custom value (optional)',
              ),
            ),
          ],
        );
      case SpecValueType.multiSelect:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final v in {...def.values, ..._multiVals})
                  FilterChip(
                    label: Text(v),
                    selected: _multiVals.contains(v),
                    selectedColor: ObsidianColors.sageTint,
                    backgroundColor: ObsidianColors.surfaceSecondary,
                    checkmarkColor: ObsidianColors.sage,
                    side: BorderSide(
                      color: _multiVals.contains(v)
                          ? ObsidianColors.sageBorder
                          : ObsidianColors.outline,
                    ),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _multiVals.add(v);
                      } else {
                        _multiVals.remove(v);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customValCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Add custom option',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    final clean = _customValCtrl.text.trim();
                    if (clean.isNotEmpty) {
                      setState(() {
                        _multiVals.add(clean);
                        _customValCtrl.clear();
                      });
                    }
                  },
                  child: const Text('Add'),
                ),
              ],
            ),
          ],
        );
      case SpecValueType.boolean:
        return Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            value: _boolVal,
            title: Text(_boolVal ? 'Yes' : 'No'),
            onChanged: (v) => setState(() => _boolVal = v),
          ),
        );
      case SpecValueType.text:
        return TextField(
          controller: _textCtrl,
          decoration: const InputDecoration(hintText: 'Enter value...'),
        );
    }
  }
}
