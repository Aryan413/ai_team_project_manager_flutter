import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_models.dart';
import '../services/backend_service.dart';
import 'project_detail_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _service = BackendService();
  late Future<List<ProjectModel>> _projectsFuture;

  @override
  void initState() {
    super.initState();
    _projectsFuture = _service.getProjects();
  }

  void _refresh() {
    setState(() {
      _projectsFuture = _service.getProjects();
    });
  }

  Future<void> _openCreateProjectDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ideaCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final repoCtrl = TextEditingController();
    bool saving = false;

    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Team Project'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Project Title *',
                    hintText: 'e.g. Smart Campus Assistant',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Description',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ideaCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Project Idea / Synopsis (for AI Planner)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Repository Owner',
                    hintText: 'e.g. your-github-username',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: repoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Repository Name',
                    hintText: 'e.g. ai-team-project',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty) return;
                      setDialogState(() => saving = true);
                      try {
                        await _service.createProject(
                          title: titleCtrl.text,
                          description: descCtrl.text,
                          ideaText: ideaCtrl.text,
                          repositoryOwner: ownerCtrl.text,
                          repositoryName: repoCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Failed: $e')),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Creating...' : 'Create'),
            ),
          ],
        ),
      ),
    );

    if (created == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final userEmail = Supabase.instance.client.auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Team Projects'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out ($userEmail)',
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateProjectDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: FutureBuilder<List<ProjectModel>>(
          future: _projectsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Error loading projects:\n${snapshot.error}'),
                ),
              );
            }
            final projects = snapshot.data ?? [];
            if (projects.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Text(
                      'No projects yet.\nTap "New Project" to create one.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: projects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final project = projects[index];
                final hasRepo = project.repositoryOwner != null &&
                    project.repositoryName != null;
                return Card(
                  child: ListTile(
                    title: Text(
                      project.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (project.description != null)
                          Text(project.description!),
                        if (hasRepo)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'GitHub: ${project.repositoryOwner}/${project.repositoryName}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProjectDetailScreen(project: project),
                      ),
                    ).then((_) => _refresh()),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
