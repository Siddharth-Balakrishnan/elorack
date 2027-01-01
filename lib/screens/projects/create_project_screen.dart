import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/widgets/studio_selectors.dart';
import '../../models/hardware_project.dart';
import '../../providers/project_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';

class CreateProjectScreen extends StatefulWidget {
  final String? editProjectId;

  const CreateProjectScreen({
    super.key,
    this.editProjectId,
  });

  @override
  State<CreateProjectScreen> createState() => _CreateProjectScreenState();
}

class _CreateProjectScreenState extends State<CreateProjectScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _memberInputController;

  String _categoryIconKey = 'iot';
  ProjectStatus _status = ProjectStatus.planning;
  ProjectPriority _priority = ProjectPriority.medium;
  int _completionPercent = 0;
  int _healthScore = 100;
  DateTime? _targetDate;
  final List<String> _teamMembers = [];

  bool _isSaving = false;

  final List<Map<String, dynamic>> _iconPresets = [
    {'key': 'iot', 'icon': Icons.cloud_sync_rounded, 'label': 'IoT'},
    {'key': 'drone', 'icon': Icons.flight_takeoff_rounded, 'label': 'Drone'},
    {'key': 'gaming', 'icon': Icons.sports_esports_rounded, 'label': 'Gaming'},
    {'key': 'robotics', 'icon': Icons.smart_toy_rounded, 'label': 'Robotics'},
    {'key': 'automation', 'icon': Icons.settings_remote_rounded, 'label': 'Automation'},
    {'key': 'wearable', 'icon': Icons.watch_rounded, 'label': 'Wearable'},
    {'key': 'audio', 'icon': Icons.graphic_eq_rounded, 'label': 'Audio'},
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descController = TextEditingController();
    _memberInputController = TextEditingController();

    if (widget.editProjectId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadExistingProject();
      });
    } else {
      _teamMembers.add('Alex Vardhan');
      _targetDate = DateTime.now().add(const Duration(days: 30));
    }
  }

  void _loadExistingProject() {
    final proj = context.read<ProjectProvider>().getProjectById(widget.editProjectId!);
    if (proj != null) {
      setState(() {
        _nameController.text = proj.name;
        _descController.text = proj.description;
        _categoryIconKey = proj.categoryIconKey;
        _status = proj.status;
        _priority = proj.priority;
        _completionPercent = proj.completionPercent;
        _healthScore = proj.healthScore;
        _targetDate = proj.targetDate;
        _teamMembers.clear();
        _teamMembers.addAll(proj.teamMembers);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _memberInputController.dispose();
    super.dispose();
  }

  void _addTeamMember() {
    final name = _memberInputController.text.trim();
    if (name.isNotEmpty && !_teamMembers.contains(name)) {
      setState(() {
        _teamMembers.add(name);
        _memberInputController.clear();
      });
    }
  }

  Future<void> _pickTargetDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now.add(const Duration(days: 14)),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (picked != null) {
      setState(() => _targetDate = picked);
    }
  }

  Future<void> _saveProject() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final projectProvider = context.read<ProjectProvider>();

      if (widget.editProjectId != null) {
        final existing = projectProvider.getProjectById(widget.editProjectId!);
        if (existing != null) {
          final updated = existing.copyWith(
            name: _nameController.text.trim(),
            description: _descController.text.trim(),
            categoryIconKey: _categoryIconKey,
            status: _status,
            priority: _priority,
            completionPercent: _completionPercent,
            healthScore: _healthScore,
            targetDate: _targetDate,
            teamMembers: _teamMembers,
          );
          await projectProvider.updateProject(updated);
        }
      } else {
        final newProject = HardwareProject(
          id: const Uuid().v4(),
          name: _nameController.text.trim(),
          description: _descController.text.trim(),
          categoryIconKey: _categoryIconKey,
          status: _status,
          priority: _priority,
          completionPercent: _completionPercent,
          healthScore: _healthScore,
          targetDate: _targetDate,
          teamMembers: _teamMembers,
          allocations: const [],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await projectProvider.createProject(newProject);
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.editProjectId != null
                  ? 'Updated project ${_nameController.text}.'
                  : 'Created project ${_nameController.text}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editProjectId != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Project' : 'New Project'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: GlassBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // Basic Information Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Basic Information',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Project Name *',
                        hintText: 'e.g. Smart Garden IoT',
                      ),
                      validator: (val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description *',
                        hintText: 'Objectives, hardware scope, and testing goals...',
                      ),
                      validator: (val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Category Icon',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _iconPresets.map((preset) {
                        final isSelected = _categoryIconKey == preset['key'];
                        return GestureDetector(
                          onTap: () => setState(() => _categoryIconKey = preset['key'] as String),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primary : AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  preset['icon'] as IconData,
                                  size: 14,
                                  color: isSelected ? const Color(0xFF191512) : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  preset['label'] as String,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                    color: isSelected ? const Color(0xFF191512) : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Schedule & Priority Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Schedule & Status',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date picker using exact same filled InputDecorator chrome as TextFields & dropdowns
                        Expanded(
                          child: InkWell(
                            onTap: _pickTargetDate,
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Target Date',
                                suffixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              child: Text(
                                _targetDate != null
                                    ? DateFormat('dd/MM/yyyy').format(_targetDate!)
                                    : 'Select date',
                                style: AppTypography.tabular(
                                  fontSize: 13.5,
                                  color: _targetDate != null
                                      ? AppColors.textPrimary
                                      : AppColors.textTertiary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: StudioSelectField<ProjectPriority>(
                            label: 'Priority',
                            sheetTitle: 'Project Priority',
                            searchable: false,
                            value: _priority,
                            options: ProjectPriority.values
                                .map((p) => StudioOption(
                                      value: p,
                                      label: p.label,
                                      color: p == ProjectPriority.high
                                          ? ObsidianColors.coral
                                          : p == ProjectPriority.medium
                                              ? ObsidianColors.amber
                                              : ObsidianColors.sage,
                                      icon: Icons.flag_outlined,
                                    ))
                                .toList(),
                            onChanged: (p) => setState(() => _priority = p),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Current Status',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StudioChipSelector<ProjectStatus>(
                      value: _status,
                      options: ProjectStatus.values
                          .map((s) => StudioOption(
                                value: s,
                                label: s.label,
                                color: ObsidianColors.sage,
                              ))
                          .toList(),
                      onChanged: (s) => setState(() => _status = s),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Completion Progress',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '$_completionPercent%',
                          style: AppTypography.tabular(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _completionPercent.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: (v) => setState(() => _completionPercent = v.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Team Members Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Team Members',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Add engineers and contributors by name',
                      style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _memberInputController,
                            decoration: const InputDecoration(
                              hintText: 'Enter teammate name',
                            ),
                            onSubmitted: (_) => _addTeamMember(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _addTeamMember,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: const Color(0xFF191512),
                            minimumSize: const Size(44, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_teamMembers.isEmpty)
                      const Text(
                        'No team members assigned yet.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _teamMembers.map((member) {
                          return Chip(
                            backgroundColor: AppColors.surfaceMuted,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            avatar: CircleAvatar(
                              backgroundColor: AppColors.primaryLight,
                              child: Text(
                                member.isNotEmpty ? member[0].toUpperCase() : '?',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            label: Text(
                              member,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            deleteIcon: const Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            onDeleted: () {
                              setState(() => _teamMembers.remove(member));
                            },
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveProject,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Color(0xFFF2ECE1), strokeWidth: 2),
                          )
                        : Text(isEdit ? 'Save Changes' : 'Create Project'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
