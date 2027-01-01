import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../core/widgets/profile_avatar.dart';
import '../core/widgets/studio_feedback.dart';
import '../providers/settings_provider.dart';

/// Polished Obsidian Studio Edit Profile modal bottom sheet sharing the single
/// canonical [ProfileAvatarWidget] & [ProfileAvatarCatalog] with [SettingsScreen].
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

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _nameCtrl = TextEditingController(text: s.userName);
    _roleCtrl = TextEditingController(text: s.userRole);
    _labCtrl = TextEditingController(text: s.labName);
    _emailCtrl = TextEditingController(text: s.userEmail);
    _avatarVariant =
        s.avatarVariant.clamp(0, ProfileAvatarCatalog.specs.length - 1);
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
      StudioFeedback.success(context, 'Profile updated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Live Preview Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: ObsidianColors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: ObsidianColors.outlineSubtle,
                            ),
                          ),
                          child: Row(
                            children: [
                              ProfileAvatarWidget(
                                variant: _avatarVariant,
                                size: 58,
                                borderRadius: 16,
                                selected: true,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _nameCtrl.text.trim().isEmpty
                                          ? 'Your Name'
                                          : _nameCtrl.text.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ObsidianTypography.sans(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _roleCtrl.text.trim().isEmpty
                                          ? 'Role / Specialty'
                                          : _roleCtrl.text.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ObsidianTypography.sans(
                                        fontSize: 12,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      _labCtrl.text.trim().isEmpty
                                          ? 'Workbench'
                                          : _labCtrl.text.trim(),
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
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Avatar',
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: ProfileAvatarCatalog.specs.map((spec) {
                            final isSelected = _avatarVariant == spec.id;
                            return Semantics(
                              selected: isSelected,
                              button: true,
                              label: spec.label,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _avatarVariant = spec.id),
                                child: ProfileAvatarWidget(
                                  variant: spec.id,
                                  size: 46,
                                  borderRadius: 14,
                                  selected: isSelected,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Personal Information',
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.sand,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _nameCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Display Name',
                          ),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _roleCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Role / Tagline',
                            hintText: 'e.g. Lab · Maker · Developer',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Workbench',
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.sand,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _labCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Workbench / Lab Name',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Contact',
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.sand,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email Address',
                          ),
                          validator: (v) {
                            final clean = (v ?? '').trim();
                            if (clean.isEmpty) return 'Required';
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
}
