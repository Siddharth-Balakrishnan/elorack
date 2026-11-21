import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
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
    {'key': 'iot', 'icon': Icons.cloud_sync_rounded, 'label': 'IoT / Cloud'},
    {'key': 'drone', 'icon': Icons.flight_takeoff_rounded, 'label': 'Drone / Flight'},
    {'key': 'gaming', 'icon': Icons.sports_esports_rounded, 'label': 'Gaming / Retro'},
    {'key': 'robotics', 'icon': Icons.smart_toy_rounded, 'label': 'Robotics'},
    {'key': 'automation', 'icon': Icons.settings_remote_rounded, 'label': 'Automation'},
    {'key': 'wearable', 'icon': Icons.watch_rounded, 'label': 'Wearable'},
    {'key': 'audio', 'icon': Icons.graphic_eq_rounded, 'label': 'Audio / DSP'},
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
            backgroundColor: AppColors.textPrimary,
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

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(isEdit ? 'Edit Project' : 'New Project'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.pop(),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              // Basic Information Card
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'BASIC INFORMATION',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Project Name *',
                        hintText: 'e.g. Smart Garden IoT',
                        border: OutlineInputBorder(),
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
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Preset Category Icon',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _iconPresets.map((preset) {
                        final isSelected = _categoryIconKey == preset['key'];
                        return GestureDetector(
                          onTap: () => setState(() => _categoryIconKey = preset['key'] as String),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : AppColors.glassBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  preset['icon'] as IconData,
                                  size: 16,
                                  color: isSelected ? Colors.white : AppColors.textPrimary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  preset['label'] as String,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                    color: isSelected ? Colors.white : AppColors.textPrimary,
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
              const SizedBox(height: 16),

              // Schedule & Priority Card
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SCHEDULE & STATUS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _pickTargetDate,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.glassBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Target Date',
                                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _targetDate != null
                                        ? DateFormat('dd/MM/yyyy').format(_targetDate!)
                                        : 'Select Date',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<ProjectPriority>(
                            initialValue: _priority,
                            decoration: const InputDecoration(
                              labelText: 'Priority',
                              border: OutlineInputBorder(),
                            ),
                            items: ProjectPriority.values.map((p) {
                              return DropdownMenuItem(
                                value: p,
                                child: Text(p.label),
                              );
                            }).toList(),
                            onChanged: (p) => setState(() => _priority = p ?? _priority),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ProjectStatus>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Current Status',
                        border: OutlineInputBorder(),
                      ),
                      items: ProjectStatus.values.map((s) {
                        return DropdownMenuItem(
                          value: s,
                          child: Text(s.label),
                        );
                      }).toList(),
                      onChanged: (s) => setState(() => _status = s ?? _status),
                    ),
                    const SizedBox(height: 16),

                    // Completion % Slider
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Completion Progress',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        Text(
                          '$_completionPercent%',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _completionPercent.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: AppColors.primary,
                      onChanged: (v) => setState(() => _completionPercent = v.toInt()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Team Members Card (NO PHOTO UPLOADS - Names/Initials only)
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TEAM MEMBERS (NAMES ONLY)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Add engineers, makers, and contributors by name',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _memberInputController,
                            decoration: const InputDecoration(
                              hintText: 'Enter teammate name',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                            onSubmitted: (_) => _addTeamMember(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _addTeamMember,
                          style: IconButton.styleFrom(backgroundColor: AppColors.primary),
                          icon: const Icon(Icons.add, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_teamMembers.isEmpty)
                      const Text(
                        'No team members assigned yet.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _teamMembers.map((member) {
                          return Chip(
                            backgroundColor: Colors.white.withValues(alpha: 0.8),
                            side: BorderSide(color: AppColors.glassBorder),
                            avatar: CircleAvatar(
                              backgroundColor: AppColors.primaryLight,
                              child: Text(
                                member.isNotEmpty ? member[0].toUpperCase() : '?',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            label: Text(member, style: const TextStyle(fontSize: 12)),
                            deleteIcon: const Icon(Icons.close, size: 14),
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
        bottomSheet: Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.background.withValues(alpha: 0.95),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveProject,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            isEdit ? 'Save Changes' : 'Create Project',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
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
