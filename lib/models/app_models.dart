class ProfileModel {
  final String userId;
  final String? displayName;
  final String? email;

  ProfileModel({
    required this.userId,
    this.displayName,
    this.email,
  });

  String get label =>
      (displayName != null && displayName!.trim().isNotEmpty)
          ? displayName!
          : (email ?? userId.substring(0, 8));

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    return ProfileModel(
      userId: map['user_id'] as String,
      displayName: map['display_name'] as String?,
      email: map['email'] as String?,
    );
  }
}

class ProjectModel {
  final String projectId;
  final String ownerId;
  final String title;
  final String? description;
  final String? ideaText;
  final String? repositoryOwner;
  final String? repositoryName;
  final DateTime? createdAt;

  ProjectModel({
    required this.projectId,
    required this.ownerId,
    required this.title,
    this.description,
    this.ideaText,
    this.repositoryOwner,
    this.repositoryName,
    this.createdAt,
  });

  factory ProjectModel.fromMap(Map<String, dynamic> map) {
    return ProjectModel(
      projectId: map['project_id'] as String,
      ownerId: map['owner_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      ideaText: map['idea_text'] as String?,
      repositoryOwner: map['repository_owner'] as String?,
      repositoryName: map['repository_name'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }
}

class ProjectMemberModel {
  final String projectId;
  final String userId;
  final String role;
  final ProfileModel? profile;

  ProjectMemberModel({
    required this.projectId,
    required this.userId,
    required this.role,
    this.profile,
  });

  factory ProjectMemberModel.fromMap(Map<String, dynamic> map) {
    return ProjectMemberModel(
      projectId: map['project_id'] as String,
      userId: map['user_id'] as String,
      role: (map['role'] ?? 'member') as String,
      profile: map['profiles'] != null
          ? ProfileModel.fromMap(Map<String, dynamic>.from(map['profiles']))
          : null,
    );
  }
}

class PhaseModel {
  final String phaseId;
  final String projectId;
  final String phaseName;
  final int phaseOrder;
  final bool isDraft;

  PhaseModel({
    required this.phaseId,
    required this.projectId,
    required this.phaseName,
    required this.phaseOrder,
    required this.isDraft,
  });

  factory PhaseModel.fromMap(Map<String, dynamic> map) {
    return PhaseModel(
      phaseId: map['phase_id'] as String,
      projectId: map['project_id'] as String,
      phaseName: map['phase_name'] as String,
      phaseOrder: (map['phase_order'] ?? 0) as int,
      isDraft: (map['is_draft'] ?? false) as bool,
    );
  }
}

class TaskModel {
  final String taskId;
  final String projectId;
  final String? phaseId;
  final String taskCode;
  final String title;
  final String? description;
  final String? assignedTo;
  final String priority;
  final String status;
  final DateTime? dueDate;
  final num? estimatedEffort;
  final int? taskOrder;
  final bool isDraft;

  TaskModel({
    required this.taskId,
    required this.projectId,
    this.phaseId,
    required this.taskCode,
    required this.title,
    this.description,
    this.assignedTo,
    required this.priority,
    required this.status,
    this.dueDate,
    this.estimatedEffort,
    this.taskOrder,
    required this.isDraft,
  });

  bool get isOverdue {
    if (dueDate == null || status == 'completed') return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dueDate!.isBefore(today);
  }

  factory TaskModel.fromMap(Map<String, dynamic> map) {
    return TaskModel(
      taskId: map['task_id'] as String,
      projectId: map['project_id'] as String,
      phaseId: map['phase_id'] as String?,
      taskCode: (map['task_code'] ?? '') as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      assignedTo: map['assigned_to'] as String?,
      priority: (map['priority'] ?? 'medium') as String,
      status: (map['status'] ?? 'not_started') as String,
      dueDate: map['due_date'] != null
          ? DateTime.tryParse(map['due_date'].toString())
          : null,
      estimatedEffort: map['estimated_effort'] as num?,
      taskOrder: map['task_order'] as int?,
      isDraft: (map['is_draft'] ?? false) as bool,
    );
  }
}

class ActivityModel {
  final String activityId;
  final String projectId;
  final String? taskId;
  final String activityType;
  final String? oldStatus;
  final String? newStatus;
  final String? message;
  final DateTime? createdAt;

  ActivityModel({
    required this.activityId,
    required this.projectId,
    this.taskId,
    required this.activityType,
    this.oldStatus,
    this.newStatus,
    this.message,
    this.createdAt,
  });

  factory ActivityModel.fromMap(Map<String, dynamic> map) {
    return ActivityModel(
      activityId: map['activity_id'] as String,
      projectId: map['project_id'] as String,
      taskId: map['task_id'] as String?,
      activityType: (map['activity_type'] ?? 'status_change') as String,
      oldStatus: map['old_status'] as String?,
      newStatus: map['new_status'] as String?,
      message: map['message'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }
}

class ProgressModel {
  final int total;
  final int completed;
  final double percent;

  ProgressModel({
    required this.total,
    required this.completed,
    required this.percent,
  });

  factory ProgressModel.empty() =>
      ProgressModel(total: 0, completed: 0, percent: 0.0);

  factory ProgressModel.fromMap(Map<String, dynamic> map) {
    return ProgressModel(
      total: (map['total'] as num?)?.toInt() ?? 0,
      completed: (map['completed'] as num?)?.toInt() ?? 0,
      percent: (map['percent'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
