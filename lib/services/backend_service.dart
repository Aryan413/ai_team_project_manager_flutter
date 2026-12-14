import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/app_config.dart';
import '../models/app_models.dart';

class BackendService {
  final SupabaseClient _db = Supabase.instance.client;

  String? get currentUserId => _db.auth.currentUser?.id;

  String _requireToken() {
    final token = _db.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw Exception('Session expired. Please log in again.');
    }
    return token;
  }

  // ---------------- PROJECTS ----------------

  Future<List<ProjectModel>> getProjects() async {
    final res = await _db
        .from('projects')
        .select()
        .order('created_at', ascending: false);
    return (res as List)
        .map((row) => ProjectModel.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<ProjectModel> createProject({
    required String title,
    String? description,
    String? ideaText,
    String? repositoryOwner,
    String? repositoryName,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw Exception('Not logged in.');

    final inserted = await _db
        .from('projects')
        .insert({
          'owner_id': uid,
          'title': title.trim(),
          'description':
              description?.trim().isEmpty == true ? null : description?.trim(),
          'idea_text':
              ideaText?.trim().isEmpty == true ? null : ideaText?.trim(),
          'repository_owner': repositoryOwner?.trim().isEmpty == true
              ? null
              : repositoryOwner?.trim(),
          'repository_name': repositoryName?.trim().isEmpty == true
              ? null
              : repositoryName?.trim(),
        })
        .select()
        .single();

    return ProjectModel.fromMap(Map<String, dynamic>.from(inserted));
  }

  // ---------------- MEMBERS ----------------

  Future<List<ProjectMemberModel>> getMembers(String projectId) async {
    final res = await _db
        .from('project_members')
        .select('project_id, user_id, role, profiles(user_id, display_name, email)')
        .eq('project_id', projectId);

    return (res as List)
        .map((row) => ProjectMemberModel.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> addMemberByEmail({
    required String projectId,
    required String email,
  }) async {
    final profile = await _db
        .from('profiles')
        .select('user_id')
        .eq('email', email.trim().toLowerCase())
        .maybeSingle();

    if (profile == null) {
      throw Exception('No registered user found with email "$email".');
    }

    await _db.from('project_members').insert({
      'project_id': projectId,
      'user_id': profile['user_id'],
      'role': 'member',
    });
  }

  // ---------------- PHASES & TASKS ----------------

  Future<List<PhaseModel>> getPhases(
    String projectId, {
    required bool isDraft,
  }) async {
    final res = await _db
        .from('project_phases')
        .select()
        .eq('project_id', projectId)
        .eq('is_draft', isDraft)
        .order('phase_order', ascending: true);

    return (res as List)
        .map((row) => PhaseModel.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<TaskModel>> getTasks(
    String projectId, {
    required bool isDraft,
  }) async {
    final res = await _db
        .from('tasks')
        .select()
        .eq('project_id', projectId)
        .eq('is_draft', isDraft)
        .order('task_order', ascending: true)
        .order('task_code', ascending: true);

    return (res as List)
        .map((row) => TaskModel.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> updateTaskStatus({
    required String taskId,
    required String status,
  }) async {
    await _db.from('tasks').update({'status': status}).eq('task_id', taskId);
  }

  Future<void> updateTaskDetails({
    required String taskId,
    required String title,
    String? description,
    required String priority,
    String? assignedTo,
    DateTime? dueDate,
  }) async {
    await _db.from('tasks').update({
      'title': title.trim(),
      'description':
          description?.trim().isEmpty == true ? null : description?.trim(),
      'priority': priority,
      'assigned_to': assignedTo,
      'due_date': dueDate?.toIso8601String().split('T').first,
    }).eq('task_id', taskId);
  }

  Future<void> deleteDraftTask(String taskId) async {
    await _db.from('tasks').delete().eq('task_id', taskId);
  }

  // ---------------- PROGRESS & ACTIVITY ----------------

  Future<ProgressModel> getProjectProgress(String projectId) async {
    final res = await _db
        .from('project_progress')
        .select()
        .eq('project_id', projectId)
        .maybeSingle();

    if (res == null) return ProgressModel.empty();
    return ProgressModel.fromMap(Map<String, dynamic>.from(res));
  }

  Future<List<ActivityModel>> getRecentActivity(String projectId) async {
    final res = await _db
        .from('task_activity')
        .select()
        .eq('project_id', projectId)
        .order('created_at', ascending: false)
        .limit(40);

    return (res as List)
        .map((row) => ActivityModel.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Stream<List<Map<String, dynamic>>> streamTasks(String projectId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['task_id'])
        .eq('project_id', projectId);
  }

  Stream<List<Map<String, dynamic>>> streamActivity(String projectId) {
    return _db
        .from('task_activity')
        .stream(primaryKey: ['activity_id'])
        .eq('project_id', projectId)
        .order('created_at', ascending: false);
  }

  // ---------------- N8N WEBHOOKS ----------------

  Future<Map<String, dynamic>> generatePlan({
    required String projectId,
    required String ideaText,
  }) async {
    return _postToN8n(
      url: AppConfig.generatePlanUrl,
      body: {
        'project_id': projectId,
        'idea_text': ideaText,
      },
    );
  }

  Future<Map<String, dynamic>> confirmPlan(String projectId) async {
    return _postToN8n(
      url: AppConfig.confirmPlanUrl,
      body: {'project_id': projectId},
    );
  }

  Future<Map<String, dynamic>> uploadAndIngestDocument({
    required String projectId,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$projectId/$safeName';

    await _db.storage.from(AppConfig.storageBucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: true,
          ),
        );

    return _postToN8n(
      url: AppConfig.ingestDocUrl,
      body: {
        'project_id': projectId,
        'file_path': storagePath,
      },
    );
  }

  Future<Map<String, dynamic>> askProject({
    required String projectId,
    required String question,
  }) async {
    return _postToN8n(
      url: AppConfig.askProjectUrl,
      body: {
        'project_id': projectId,
        'question': question,
      },
    );
  }

  Future<Map<String, dynamic>> _postToN8n({
    required String url,
    required Map<String, dynamic> body,
  }) async {
    final token = _requireToken();
    final response = await http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    Map<String, dynamic> decoded = {};
    try {
      final raw = jsonDecode(response.body);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {
      decoded = {'error': response.body};
    }

    if (response.statusCode == 401) {
      throw Exception('Unauthorized (401). Please log out and sign in again.');
    }
    if (response.statusCode == 403) {
      throw Exception('Forbidden (403). Only the project owner or a member can run this action.');
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['ok'] == false) {
      throw Exception(
        decoded['error'] ?? 'Workflow error (HTTP ${response.statusCode})',
      );
    }

    return decoded;
  }
}
