import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/backend_service.dart';
import 'ask_project_screen.dart';
import 'members_screen.dart';
import 'plan_review_screen.dart';

class ProjectDetailScreen extends StatefulWidget {
  final ProjectModel project;
  const ProjectDetailScreen({super.key, required this.project});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  final _service = BackendService();

  static const List<String> _statusOptions = [
    'not_started',
    'in_progress',
    'submitted_for_review',
    'completed',
  ];

  static const List<String> _priorityOptions = ['low', 'medium', 'high'];

  List<PhaseModel> _phases = [];
  List<TaskModel> _activeTasks = [];
  List<TaskModel> _draftTasks = [];
  List<ProjectMemberModel> _members = [];
  List<ActivityModel> _activities = [];
  ProgressModel _progress = ProgressModel.empty();

  bool _loading = true;
  bool _generatingPlan = false;
  bool _uploadingDoc = false;

  bool get _isOwner => widget.project.ownerId == _service.currentUserId;

  @override
  void initState() {
    super.initState();
    _loadWorkspace();
  }

  Future<void> _loadWorkspace() async {
    try {
      final results = await Future.wait([
        _service.getPhases(widget.project.projectId, isDraft: false),
        _service.getTasks(widget.project.projectId, isDraft: false),
        _service.getTasks(widget.project.projectId, isDraft: true),
        _service.getMembers(widget.project.projectId),
        _service.getProjectProgress(widget.project.projectId),
        _service.getRecentActivity(widget.project.projectId),
      ]);

      if (!mounted) return;
      setState(() {
        _phases = results[0] as List<PhaseModel>;
        _activeTasks = results[1] as List<TaskModel>;
        _draftTasks = results[2] as List<TaskModel>;
        _members = results[3] as List<ProjectMemberModel>;
        _progress = results[4] as ProgressModel;
        _activities = results[5] as List<ActivityModel>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading project: $e')),
      );
    }
  }

  Future<void> _triggerGeneratePlan() async {
    final ideaCtrl = TextEditingController(
      text: widget.project.ideaText ??
          widget.project.description ??
          widget.project.title,
    );

    final idea = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate AI Development Plan'),
        content: TextField(
          controller: ideaCtrl,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Project Idea / Scope Description',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, ideaCtrl.text.trim()),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Generate'),
          ),
        ],
      ),
    );

    if (idea == null || idea.isEmpty) return;

    setState(() => _generatingPlan = true);
    try {
      await _service.generatePlan(
        projectId: widget.project.projectId,
        ideaText: idea,
      );
      await _loadWorkspace();
      if (!mounted) return;
      await _openPlanReview();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _generatingPlan = false);
    }
  }

  Future<void> _openPlanReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlanReviewScreen(project: widget.project),
      ),
    );
    await _loadWorkspace();
  }

  Future<void> _uploadProposalDocument() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'txt'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read selected file bytes.')),
      );
      return;
    }

    final ext = (file.extension ?? '').toLowerCase();
    final contentType = ext == 'pdf' ? 'application/pdf' : 'text/plain';

    setState(() => _uploadingDoc = true);
    try {
      final res = await _service.uploadAndIngestDocument(
        projectId: widget.project.projectId,
        fileName: file.name,
        bytes: bytes,
        contentType: contentType,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Document indexed (${res['chunks'] ?? 'OK'} chunks) for AI Plan & Ask.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload/Ingest error: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploadingDoc = false);
    }
  }

  Future<void> _openEditTaskSheet(TaskModel task) async {
    final titleCtrl = TextEditingController(text: task.title);
    final descCtrl = TextEditingController(text: task.description ?? '');
    String selectedPriority =
        _priorityOptions.contains(task.priority) ? task.priority : 'medium';
    String? selectedAssignee = task.assignedTo;
    DateTime? selectedDueDate = task.dueDate;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit ${task.taskCode}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Task Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: selectedAssignee,
                  decoration: const InputDecoration(
                    labelText: 'Assign To Member',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Unassigned'),
                    ),
                    ..._members.map(
                      (m) => DropdownMenuItem<String?>(
                        value: m.userId,
                        child: Text(m.profile?.label ?? m.userId),
                      ),
                    ),
                  ],
                  onChanged: (val) =>
                      setSheetState(() => selectedAssignee = val),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedPriority,
                  decoration: const InputDecoration(
                    labelText: 'Priority',
                    border: OutlineInputBorder(),
                  ),
                  items: _priorityOptions
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setSheetState(() => selectedPriority = val);
                    }
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    selectedDueDate == null
                        ? 'Set Due Date'
                        : 'Due: ${selectedDueDate!.toIso8601String().split('T').first}',
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDueDate ?? DateTime.now(),
                      firstDate: DateTime(2025),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      setSheetState(() => selectedDueDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await _service.updateTaskDetails(
                              taskId: task.taskId,
                              title: titleCtrl.text,
                              description: descCtrl.text,
                              priority: selectedPriority,
                              assignedTo: selectedAssignee,
                              dueDate: selectedDueDate,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadWorkspace();
                          } catch (e) {
                            setSheetState(() => saving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Save error: $e')),
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _memberName(String? userId) {
    if (userId == null) return 'Unassigned';
    for (final m in _members) {
      if (m.userId == userId) return m.profile?.label ?? 'Member';
    }
    return 'Member';
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = _service.currentUserId;
    final myTasks =
        _activeTasks.where((t) => t.assignedTo == myUserId).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.project.title),
          actions: [
            if (_uploadingDoc)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              IconButton(
                icon: const Icon(Icons.upload_file),
                tooltip: 'Upload Proposal PDF/TXT (RAG)',
                onPressed: _uploadProposalDocument,
              ),
            IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              tooltip: 'Ask Your Project (RAG)',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AskProjectScreen(project: widget.project),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.group_outlined),
              tooltip: 'Team Members',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MembersScreen(project: widget.project),
                ),
              ).then((_) => _loadWorkspace()),
            ),
            if (_isOwner)
              IconButton(
                icon: _generatingPlan
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                tooltip: 'Generate AI Plan',
                onPressed: _generatingPlan ? null : _triggerGeneratePlan,
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'All Tasks'),
              Tab(text: 'My Tasks'),
              Tab(text: 'Activity'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Project Progress: ${_progress.percent.toStringAsFixed(1)}%',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${_progress.completed} / ${_progress.total} completed',
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (_progress.percent / 100.0).clamp(0.0, 1.0),
                        ),
                      ],
                    ),
                  ),
                  if (_draftTasks.isNotEmpty)
                    MaterialBanner(
                      content: Text(
                        '${_draftTasks.length} AI-generated draft tasks are ready for review.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: _openPlanReview,
                          child: const Text('Review & Confirm'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildPhaseGroupedTasks(),
                        _buildFlatTaskList(
                          myTasks,
                          emptyText: 'No tasks assigned to you yet.',
                        ),
                        _buildActivityFeed(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPhaseGroupedTasks() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _service.streamTasks(widget.project.projectId),
      builder: (context, snapshot) {
        final liveTasks = snapshot.hasData
            ? snapshot.data!
                .map((r) => TaskModel.fromMap(Map<String, dynamic>.from(r)))
                .where((t) => !t.isDraft)
                .toList()
            : _activeTasks;

        if (liveTasks.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No active tasks yet.'),
                  if (_isOwner) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _generatingPlan ? null : _triggerGeneratePlan,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Generate AI Plan'),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        if (_phases.isEmpty) {
          return _buildFlatTaskList(liveTasks, emptyText: 'No tasks yet.');
        }

        final phaseIds = _phases.map((p) => p.phaseId).toSet();
        final ungrouped = liveTasks
            .where((t) => t.phaseId == null || !phaseIds.contains(t.phaseId))
            .toList();

        return RefreshIndicator(
          onRefresh: _loadWorkspace,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              ..._phases.map((phase) {
                final phaseTasks = liveTasks
                    .where((t) => t.phaseId == phase.phaseId)
                    .toList();
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    initiallyExpanded: true,
                    title: Text(
                      'Phase ${phase.phaseOrder}: ${phase.phaseName}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${phaseTasks.length} tasks'),
                    children: phaseTasks.map(_buildTaskTile).toList(),
                  ),
                );
              }),
              if (ungrouped.isNotEmpty)
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: true,
                    title: const Text('General Tasks'),
                    children: ungrouped.map(_buildTaskTile).toList(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFlatTaskList(List<TaskModel> tasks, {required String emptyText}) {
    if (tasks.isEmpty) {
      return Center(child: Text(emptyText));
    }
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: tasks.length,
        itemBuilder: (_, i) => Card(child: _buildTaskTile(tasks[i])),
      ),
    );
  }

  Widget _buildTaskTile(TaskModel task) {
    final currentStatus =
        _statusOptions.contains(task.status) ? task.status : 'not_started';

    return ListTile(
      onTap: () => _openEditTaskSheet(task),
      title: Text(
        '${task.taskCode}: ${task.title}',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: task.isOverdue ? Colors.red : null,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (task.description != null && task.description!.isNotEmpty)
            Text(task.description!, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              Text('Assignee: ${_memberName(task.assignedTo)}'),
              Text('Priority: ${task.priority}'),
              if (task.dueDate != null)
                Text(
                  'Due: ${task.dueDate!.toIso8601String().split('T').first}',
                  style: TextStyle(
                    color: task.isOverdue ? Colors.red : null,
                    fontWeight: task.isOverdue ? FontWeight.bold : null,
                  ),
                ),
            ],
          ),
        ],
      ),
      trailing: DropdownButton<String>(
        value: currentStatus,
        underline: const SizedBox(),
        items: _statusOptions
            .map(
              (s) => DropdownMenuItem(
                value: s,
                child: Text(
                  s.replaceAll('_', ' '),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (newStatus) async {
          if (newStatus == null || newStatus == task.status) return;
          await _service.updateTaskStatus(
            taskId: task.taskId,
            status: newStatus,
          );
          await _loadWorkspace();
        },
      ),
    );
  }

  Widget _buildActivityFeed() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _service.streamActivity(widget.project.projectId),
      builder: (context, snapshot) {
        final items = snapshot.hasData
            ? snapshot.data!
                .map((r) => ActivityModel.fromMap(Map<String, dynamic>.from(r)))
                .toList()
            : _activities;

        if (items.isEmpty) {
          return const Center(
            child: Text('No activity yet. Push a commit or update a task!'),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final item = items[i];
            final IconData icon;
            if (item.activityType == 'commit') {
              icon = Icons.code;
            } else if (item.activityType == 'assignment') {
              icon = Icons.person_add_alt_1;
            } else {
              icon = Icons.sync_alt;
            }

            return ListTile(
              leading: Icon(icon),
              title: Text(item.message ?? item.activityType),
              subtitle: Text(
                '${item.activityType}${item.createdAt != null ? ' • ${item.createdAt!.toLocal().toString().substring(0, 16)}' : ''}',
              ),
            );
          },
        );
      },
    );
  }
}
