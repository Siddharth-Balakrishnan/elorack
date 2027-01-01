import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../providers/settings_provider.dart';

/// Polished Obsidian Studio Edit Profile modal bottom sheet (R03 §10).
class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const EditProfileSheet(),
    );
  }

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _roleCtrl;
  late final TextEditingController _labCtrl;
  late final TextEditingController _emailCtrl;
  late int _avatarVariant;

  static const _avatarSpecs = [
    (ObsidianColors.sage, Icons.memory_rounded),
    (ObsidianColors.sand, Icons.handyman_rounded),
    (ObsidianColors.amber, Icons.bolt_rounded),
    (ObsidianColors.coral, Icons.rocket_launch_rounded),
    (Color(0xFF9EB5B8), Icons.sensors_rounded),
    (Color(0xFFC2B2C9), Icons.developer_board_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _nameCtrl = TextEditingController(text: s.userName);
    _roleCtrl = TextEditingController(text: s.userRole);
    _labCtrl = TextEditingController(text: s.labName);
    _emailCtrl = TextEditingController(text: s.userEmail);
    _avatarVariant = s.avatarVariant.clamp(0, _avatarSpecs.length - 1);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _roleCtrl.dispose();
    _labCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await context.read<SettingsProvider>().updateProfile(
          _nameCtrl.text.trim(),
          _emailCtrl.text.trim(),
          role: _roleCtrl.text.trim(),
          labName: _labCtrl.text.trim(),
          avatarVariant: _avatarVariant,
        );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final (accent, icon) = _avatarSpecs[_avatarVariant];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
          child: Form(
            key: _formKey,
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
                  'Edit Profile',
                  style: ObsidianTypography.sans(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Avatar & display preview
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.55),
                                    width: 1.8,
                                  ),
                                ),
                                child: Icon(icon, size: 32, color: accent),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _nameCtrl.text.trim().isEmpty
                                    ? 'Maker'
                                    : _nameCtrl.text.trim(),
                                style: ObsidianTypography.sans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Bundled avatar options
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < _avatarSpecs.length; i++)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () =>
                                      setState(() => _avatarVariant = i),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: _avatarSpecs[i]
                                          .$1
                                          .withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: i == _avatarVariant
                                            ? _avatarSpecs[i].$1
                                            : Colors.transparent,
                                        width: 1.8,
                                      ),
                                    ),
                                    child: Icon(
                                      _avatarSpecs[i].$2,
                                      size: 17,
                                      color: _avatarSpecs[i].$1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _section('Personal Information'),
                        TextFormField(
                          controller: _nameCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Name *'),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _roleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Role / Tagline',
                          ),
                        ),
                        const SizedBox(height: 16),
                        _section('Workbench'),
                        TextFormField(
                          controller: _labCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Lab / Workbench Name',
                          ),
                        ),
                        const SizedBox(height: 16),
                        _section('Contact'),
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email (Optional)',
                          ),
                          validator: (v) {
                            final clean = v?.trim() ?? '';
                            if (clean.isEmpty) return null;
                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(clean)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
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
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _save,
                        child: const Text('Save Changes'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: ObsidianTypography.sans(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.sand,
          ),
        ),
      );
}
