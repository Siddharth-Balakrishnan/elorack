import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';

/// Compact Obsidian Studio bottom sheet for editing ONLY a component's
/// physical storage location (Bin / Shelf / custom text) without opening the
/// full component intake/edit form (R03.3.1).
class LocationEditorSheet extends StatefulWidget {
  final String currentLocation;
  final String rackLabel;
  final List<String> recentLocations;

  const LocationEditorSheet({
    super.key,
    required this.currentLocation,
    required this.rackLabel,
    this.recentLocations = const [],
  });

  static Future<String?> show(
    BuildContext context, {
    required String currentLocation,
    required String rackLabel,
    List<String> recentLocations = const [],
  }) {
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LocationEditorSheet(
        currentLocation: currentLocation,
        rackLabel: rackLabel,
        recentLocations: recentLocations,
      ),
    );
  }

  @override
  State<LocationEditorSheet> createState() => _LocationEditorSheetState();
}

class _LocationEditorSheetState extends State<LocationEditorSheet> {
  final _binCtrl = TextEditingController();
  final _shelfCtrl = TextEditingController();
  final _customCtrl = TextEditingController();
  bool _useCustom = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cur = widget.currentLocation.trim();
    final m = RegExp(
      r'^bin\s*([a-z0-9\-]+)\s*[·•,\-/]\s*(?:shelf|s)\s*([a-z0-9\-]+)$',
      caseSensitive: false,
    ).firstMatch(cur);
    if (m != null) {
      _binCtrl.text = m.group(1) ?? '';
      _shelfCtrl.text = m.group(2) ?? '';
      _customCtrl.text = cur;
      _useCustom = false;
    } else {
      _customCtrl.text = cur;
      _useCustom = cur.isNotEmpty;
    }
  }

  @override
  void dispose() {
    _binCtrl.dispose();
    _shelfCtrl.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  String _compose() {
    if (_useCustom) return _customCtrl.text.trim();
    final bin = _binCtrl.text.trim();
    final shelf = _shelfCtrl.text.trim();
    if (bin.isEmpty && shelf.isEmpty) return '';
    if (shelf.isEmpty) return 'Bin $bin';
    if (bin.isEmpty) return 'Shelf $shelf';
    return 'Bin $bin · S$shelf';
  }

  void _save() {
    final result = _compose();
    if (result.isEmpty) {
      setState(() => _error = 'Enter a bin/shelf or custom location.');
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final suggestions = widget.recentLocations
        .where((l) => l.trim().isNotEmpty && l != widget.currentLocation)
        .take(6)
        .toList();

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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Location',
                          style: ObsidianTypography.sans(
                            fontSize: 19.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Rack: ${widget.rackLabel}',
                          style: ObsidianTypography.mono(
                            fontSize: 11,
                            color: ObsidianColors.sand,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _useCustom = !_useCustom;
                      _error = null;
                    }),
                    style: TextButton.styleFrom(
                      foregroundColor: ObsidianColors.sage,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(_useCustom ? 'Bin / Shelf' : 'Custom'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Current: ${widget.currentLocation}',
                style: ObsidianTypography.mono(
                  fontSize: 11,
                  color: ObsidianColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              if (!_useCustom)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _binCtrl,
                        autofocus: true,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                        decoration: const InputDecoration(
                          labelText: 'Bin',
                          hintText: 'e.g. A1, E2',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _shelfCtrl,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                        onSubmitted: (_) => _save(),
                        decoration: const InputDecoration(
                          labelText: 'Shelf',
                          hintText: 'e.g. 1, 5',
                        ),
                      ),
                    ),
                  ],
                )
              else
                TextField(
                  controller: _customCtrl,
                  autofocus: true,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'Custom Location',
                    hintText: 'e.g. Drawer 3 · ESD Tray',
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: ObsidianTypography.sans(
                    fontSize: 12,
                    color: ObsidianColors.coral,
                  ),
                ),
              ],
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Previously Used',
                  style: ObsidianTypography.sans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: suggestions
                      .map((loc) => ActionChip(
                            label: Text(
                              loc,
                              style: ObsidianTypography.mono(
                                fontSize: 11,
                                color: ObsidianColors.textPrimary,
                              ),
                            ),
                            backgroundColor: ObsidianColors.surfaceSecondary,
                            side: const BorderSide(
                              color: ObsidianColors.outline,
                            ),
                            onPressed: () {
                              Navigator.of(context).pop(loc);
                            },
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _save,
                      child: const Text('Save Location'),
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
