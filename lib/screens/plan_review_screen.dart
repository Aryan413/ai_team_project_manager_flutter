import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/backend_service.dart';

class PlanReviewScreen extends StatefulWidget {
  final ProjectModel project;
  const PlanReviewScreen({super.key, required this.project});

  @override
  State<PlanReviewScreen> createState() => _PlanReviewScreenState();
}

class _PlanReviewScreenState extends State<PlanReviewScreen> {
  final _service = BackendService();
  List<PhaseModel> _draftPhases = [];
  List<TaskModel> _draftTasks = [];
  bool _loading = true;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  Future<void> _loadDrafts() async {
    setState(() => _loading = true);
    try {
      final phases =
          await _service.getPhases(widget.project.projectId, isDraft: true);
      final tasks =
          await _service.getTasks(widget.project.projectId, isDraft: true);
      if (!mounted) return;
      setState(() {
        _draftPhases = phases;
        _draftTasks = tasks;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading drafts: $e')),
      );
    }
  }

  Future<void> _editDraftTask(TaskModel task) async {
    final titleCtrl = TextEditingController(text: task.title);
    final descCtrl = TextEditingController(text: task.description ?? '');
    String priority = ['low', 'medium', 'high'].contains(task.priority)
        ? task.priority
        : 'medium';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Edit ${task.taskCode}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: const ['low', 'medium', 'high']
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => priority = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                await _service.updateTaskDetails(
                  taskId: task.taskId,
                  title: titleCtrl.text,
                  description: descCtrl.text,
                  priority: priority,
                  assignedTo: task.assignedTo,
                  dueDate: task.dueDate,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) await _loadDrafts();
  }

  Future<void> _confirmPlan() async {
    setState(() => _confirming = true);
    try {
      await _service.confirmPlan(widget.project.projectId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plan confirmed! Tasks are now active.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phaseNames = {
      for (final p in _draftPhases) p.phaseId: p.phaseName,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review AI Plan'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed:
                (_confirming || _draftTasks.isEmpty) ? null : _confirmPlan,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(
              _confirming
                  ? 'Confirming Plan...'
                  : 'Confirm Plan (${_draftTasks.length} Tasks)',
            ),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _draftTasks.isEmpty
              ? const Center(child: Text('No draft tasks found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _draftTasks.length,
                  itemBuilder: (_, i) {
                    final task = _draftTasks[i];
                    final phaseLabel = phaseNames[task.phaseId] ?? 'Phase';
                    return Card(
                      child: ListTile(
                        title: Text('${task.taskCode}: ${task.title}'),
                        subtitle: Text(
                          '$phaseLabel • Priority: ${task.priority}'
                          '${task.description != null ? '\n${task.description}' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _editDraftTask(task),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await _service.deleteDraftTask(task.taskId);
                                await _loadDrafts();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
