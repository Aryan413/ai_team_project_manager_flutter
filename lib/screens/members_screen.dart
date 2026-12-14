import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/backend_service.dart';

class MembersScreen extends StatefulWidget {
  final ProjectModel project;
  const MembersScreen({super.key, required this.project});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _service = BackendService();
  final _emailCtrl = TextEditingController();
  List<ProjectMemberModel> _members = [];
  bool _loading = true;
  bool _adding = false;

  bool get _isOwner => widget.project.ownerId == _service.currentUserId;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() => _loading = true);
    try {
      final list = await _service.getMembers(widget.project.projectId);
      if (!mounted) return;
      setState(() {
        _members = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _addMember() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) return;

    setState(() => _adding = true);
    try {
      await _service.addMemberByEmail(
        projectId: widget.project.projectId,
        email: email,
      );
      _emailCtrl.clear();
      await _loadMembers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Team member added!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Project Team (5 Members)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_isOwner) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Teammate Email',
                        hintText: 'user2@test.com',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _adding ? null : _addMember,
                    child: Text(_adding ? '...' : 'Add'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _members.length,
                      itemBuilder: (_, i) {
                        final m = _members[i];
                        return ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person),
                          ),
                          title: Text(m.profile?.label ?? m.userId),
                          subtitle: Text(m.profile?.email ?? ''),
                          trailing: Chip(label: Text(m.role)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
