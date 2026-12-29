import 'package:equatable/equatable.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is String) return v.toLowerCase() == 'true' || v == '1';
  if (v is num) return v != 0;
  return fallback;
}

class ChecklistSummary extends Equatable {
  final int total;
  final int completed;
  final int percentage;

  const ChecklistSummary({
    this.total = 0,
    this.completed = 0,
    this.percentage = 0,
  });

  factory ChecklistSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ChecklistSummary();
    return ChecklistSummary(
      total: _asInt(json['total']),
      completed: _asInt(json['completed']),
      percentage: _asInt(json['percentage']),
    );
  }

  @override
  List<Object?> get props => [total, completed, percentage];
}

class TotalTimeSpent extends Equatable {
  final int totalSeconds;
  final int hours;
  final int minutes;
  final int seconds;
  final double totalHours;
  final String display;

  const TotalTimeSpent({
    this.totalSeconds = 0,
    this.hours = 0,
    this.minutes = 0,
    this.seconds = 0,
    this.totalHours = 0,
    this.display = '0m',
  });

  factory TotalTimeSpent.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TotalTimeSpent();
    return TotalTimeSpent(
      totalSeconds: _asInt(json['total_seconds']),
      hours: _asInt(json['hours']),
      minutes: _asInt(json['minutes']),
      seconds: _asInt(json['seconds']),
      totalHours: _asDouble(json['total_hours']),
      display: json['display']?.toString() ?? '0m',
    );
  }

  @override
  List<Object?> get props =>
      [totalSeconds, hours, minutes, seconds, totalHours, display];
}

class TaskActiveTimer extends Equatable {
  final int id;
  final DateTime? startTime;
  final DateTime? endTime;
  final String description;
  final String? userName;
  final bool isManual;

  const TaskActiveTimer({
    required this.id,
    this.startTime,
    this.endTime,
    this.description = '',
    this.userName,
    this.isManual = false,
  });

  factory TaskActiveTimer.fromJson(Map<String, dynamic> json) {
    return TaskActiveTimer(
      id: _asInt(json['id']),
      startTime: _asDate(json['start_time']),
      endTime: _asDate(json['end_time']),
      description: json['description']?.toString() ?? '',
      userName: json['user_name']?.toString(),
      isManual: _asBool(json['is_manual']),
    );
  }

  @override
  List<Object?> get props => [id, startTime, endTime, description, userName, isManual];
}

class ChecklistItemModel extends Equatable {
  final String id;
  final String title;
  final String description;
  final String executionNotes;
  final String proofUrl;
  final bool completed;
  final DateTime? completedAt;
  final String? completedBy;
  final String? addedBy;
  final String? updatedBy;
  final DateTime? updatedAt;

  const ChecklistItemModel({
    required this.id,
    required this.title,
    this.description = '',
    this.executionNotes = '',
    this.proofUrl = '',
    this.completed = false,
    this.completedAt,
    this.completedBy,
    this.addedBy,
    this.updatedBy,
    this.updatedAt,
  });

  factory ChecklistItemModel.fromJson(Map<String, dynamic> json) {
    return ChecklistItemModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      executionNotes: json['execution_notes']?.toString() ?? '',
      proofUrl: json['proof_url']?.toString() ?? '',
      completed: _asBool(json['completed']),
      completedAt: _asDate(json['completed_at']),
      completedBy: json['completed_by']?.toString(),
      addedBy: json['added_by']?.toString(),
      updatedBy: json['updated_by']?.toString(),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        executionNotes,
        proofUrl,
        completed,
        completedAt,
        completedBy,
        addedBy,
        updatedBy,
        updatedAt,
      ];
}

class TaskCommentModel extends Equatable {
  final int id;
  final String authorName;
  final String content;
  final DateTime? createdAt;

  const TaskCommentModel({
    required this.id,
    required this.authorName,
    required this.content,
    this.createdAt,
  });

  factory TaskCommentModel.fromJson(Map<String, dynamic> json) {
    final author = json['author_name'] ??
        json['user_name'] ??
        json['created_by_name'] ??
        (json['author'] is Map ? json['author']['full_name'] : null) ??
        'Member';
    return TaskCommentModel(
      id: _asInt(json['id']),
      authorName: author.toString(),
      content: (json['content'] ?? json['text'] ?? '').toString(),
      createdAt: _asDate(json['created_at'] ?? json['updated_at']),
    );
  }

  @override
  List<Object?> get props => [id, authorName, content, createdAt];
}

class TaskConversationModel extends Equatable {
  final int id;
  final int sender;
  final String senderName;
  final int receiver;
  final String receiverName;
  final String message;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? sentAt;

  const TaskConversationModel({
    required this.id,
    required this.sender,
    required this.senderName,
    required this.receiver,
    required this.receiverName,
    required this.message,
    this.isRead = false,
    this.readAt,
    this.sentAt,
  });

  factory TaskConversationModel.fromJson(Map<String, dynamic> json) {
    return TaskConversationModel(
      id: _asInt(json['id']),
      sender: _asInt(json['sender']),
      senderName: json['sender_name']?.toString() ?? 'Unknown',
      receiver: _asInt(json['receiver']),
      receiverName: json['receiver_name']?.toString() ?? 'Unknown',
      message: json['message']?.toString() ?? '',
      isRead: _asBool(json['is_read']),
      readAt: _asDate(json['read_at']),
      sentAt: _asDate(json['sent_at'] ?? json['created_at']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        sender,
        senderName,
        receiver,
        receiverName,
        message,
        isRead,
        readAt,
        sentAt,
      ];
}

class DirectMessagePartnerModel extends Equatable {
  final int id;
  final String username;
  final String fullName;
  final String email;
  final String roleBadge;

  const DirectMessagePartnerModel({
    required this.id,
    this.username = '',
    this.fullName = '',
    this.email = '',
    this.roleBadge = '',
  });

  factory DirectMessagePartnerModel.fromJson(Map<String, dynamic> json) {
    return DirectMessagePartnerModel(
      id: _asInt(json['id']),
      username: json['username']?.toString() ?? '',
      fullName: json['full_name']?.toString() ??
          json['username']?.toString() ??
          'Partner',
      email: json['email']?.toString() ?? '',
      roleBadge: json['role_badge']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => [id, username, fullName, email, roleBadge];
}

class TaskProgressUpdateModel extends Equatable {
  final int id;
  final int percentage;
  final String updatedByName;
  final String note;
  final DateTime? updatedAt;

  const TaskProgressUpdateModel({
    required this.id,
    required this.percentage,
    required this.updatedByName,
    this.note = '',
    this.updatedAt,
  });

  factory TaskProgressUpdateModel.fromJson(Map<String, dynamic> json) {
    return TaskProgressUpdateModel(
      id: _asInt(json['id']),
      percentage: _asInt(json['percentage']),
      updatedByName: json['updated_by_name']?.toString() ?? 'Member',
      note: json['note']?.toString() ?? '',
      updatedAt: _asDate(json['updated_at'] ?? json['created_at']),
    );
  }

  @override
  List<Object?> get props => [id, percentage, updatedByName, note, updatedAt];
}

class TaskAttachmentModel extends Equatable {
  final int id;
  final String filename;
  final String fileUrl;
  final int fileSize;
  final String uploadedByName;
  final DateTime? uploadedAt;

  const TaskAttachmentModel({
    required this.id,
    required this.filename,
    this.fileUrl = '',
    this.fileSize = 0,
    this.uploadedByName = '',
    this.uploadedAt,
  });

  String get fileSizeDisplay {
    if (fileSize <= 0) return '';
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool get isReportEligible {
    final lower = filename.toLowerCase();
    return lower.endsWith('.pdf') ||
        lower.endsWith('.docx') ||
        lower.endsWith('.eml') ||
        lower.endsWith('.txt');
  }

  factory TaskAttachmentModel.fromJson(Map<String, dynamic> json) {
    return TaskAttachmentModel(
      id: _asInt(json['id']),
      filename: json['filename']?.toString() ?? 'Attachment',
      fileUrl: json['file_url']?.toString() ?? '',
      fileSize: _asInt(json['file_size']),
      uploadedByName: json['uploaded_by_name']?.toString() ?? '',
      uploadedAt: _asDate(json['uploaded_at'] ?? json['created_at']),
    );
  }

  @override
  List<Object?> get props =>
      [id, filename, fileUrl, fileSize, uploadedByName, uploadedAt];
}

class TaskTimeEntryModel extends Equatable {
  final int id;
  final String userName;
  final DateTime? startTime;
  final DateTime? endTime;
  final int durationSeconds;
  final String durationDisplay;
  final bool isManual;
  final String description;

  const TaskTimeEntryModel({
    required this.id,
    required this.userName,
    this.startTime,
    this.endTime,
    this.durationSeconds = 0,
    this.durationDisplay = '',
    this.isManual = false,
    this.description = '',
  });

  factory TaskTimeEntryModel.fromJson(Map<String, dynamic> json) {
    return TaskTimeEntryModel(
      id: _asInt(json['id']),
      userName: json['user_name']?.toString() ?? 'Member',
      startTime: _asDate(json['start_time']),
      endTime: _asDate(json['end_time']),
      durationSeconds: _asInt(json['duration_seconds']),
      durationDisplay: json['duration_display']?.toString() ?? '',
      isManual: _asBool(json['is_manual']),
      description: json['description']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => [
        id,
        userName,
        startTime,
        endTime,
        durationSeconds,
        durationDisplay,
        isManual,
        description,
      ];
}

class TaskModel extends Equatable {
  final int id;
  final String uuid;
  final String title;
  final String description;
  final String status;
  final String statusDisplay;
  final String priority;
  final String priorityDisplay;
  final String category;
  final String categoryDisplay;
  final String assignmentScope;
  final String originType;
  final bool isFranchiseTask;
  final bool isAssignedByParent;
  final DateTime? dueDate;
  final String? estimatedHours;
  final bool isOverdue;
  final bool isCurrentUserAssignee;
  final bool isCurrentUserCreator;
  final String assignedToName;
  final String createdByName;
  final int currentProgress;
  final double progressVelocity;
  final ChecklistSummary checklistSummary;
  final TotalTimeSpent totalTimeSpent;
  final int commentsCount;
  final int attachmentsCount;
  final int unreadMessagesCount;
  final TaskActiveTimer? activeTimer;

  // Detail fields
  final List<ChecklistItemModel> checklistItems;
  final List<TaskCommentModel> comments;
  final List<TaskConversationModel> conversations;
  final DirectMessagePartnerModel? directMessagePartner;
  final List<TaskProgressUpdateModel> progressUpdates;
  final List<TaskAttachmentModel> attachments;
  final List<TaskTimeEntryModel> timeEntries;

  const TaskModel({
    required this.id,
    this.uuid = '',
    required this.title,
    this.description = '',
    this.status = 'pending',
    this.statusDisplay = 'Pending',
    this.priority = 'medium',
    this.priorityDisplay = 'Medium',
    this.category = 'general',
    this.categoryDisplay = 'General',
    this.assignmentScope = 'workspace',
    this.originType = 'internal',
    this.isFranchiseTask = false,
    this.isAssignedByParent = false,
    this.dueDate,
    this.estimatedHours,
    this.isOverdue = false,
    this.isCurrentUserAssignee = false,
    this.isCurrentUserCreator = false,
    this.assignedToName = '',
    this.createdByName = '',
    this.currentProgress = 0,
    this.progressVelocity = 0,
    this.checklistSummary = const ChecklistSummary(),
    this.totalTimeSpent = const TotalTimeSpent(),
    this.commentsCount = 0,
    this.attachmentsCount = 0,
    this.unreadMessagesCount = 0,
    this.activeTimer,
    this.checklistItems = const [],
    this.comments = const [],
    this.conversations = const [],
    this.directMessagePartner,
    this.progressUpdates = const [],
    this.attachments = const [],
    this.timeEntries = const [],
  });

  String get identifier => uuid.isNotEmpty ? id.toString() : id.toString();

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final checklistJson = json['checklist_items'];
    final commentsJson = json['comments'];
    final conversationsJson = json['conversations'];
    final progressJson = json['progress_updates'];
    final attachmentsJson = json['attachments'];
    final timeEntriesJson = json['time_entries'];
    final partnerJson = json['direct_message_partner'];

    return TaskModel(
      id: _asInt(json['id']),
      uuid: json['uuid']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Untitled Task',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      statusDisplay: json['status_display']?.toString() ??
          _humanize(json['status']?.toString() ?? 'pending'),
      priority: json['priority']?.toString() ?? 'medium',
      priorityDisplay: json['priority_display']?.toString() ??
          _humanize(json['priority']?.toString() ?? 'medium'),
      category: json['category']?.toString() ?? 'general',
      categoryDisplay: json['category_display']?.toString() ??
          _humanize(json['category']?.toString() ?? 'general'),
      assignmentScope: json['assignment_scope']?.toString() ?? 'workspace',
      originType: json['origin_type']?.toString() ?? 'internal',
      isFranchiseTask: _asBool(json['is_franchise_task']),
      isAssignedByParent: _asBool(json['is_assigned_by_parent']),
      dueDate: _asDate(json['due_date']),
      estimatedHours: json['estimated_hours']?.toString(),
      isOverdue: _asBool(json['is_overdue']),
      isCurrentUserAssignee: _asBool(json['is_current_user_assignee']),
      isCurrentUserCreator: _asBool(json['is_current_user_creator']),
      assignedToName: json['assigned_to_name']?.toString() ?? '',
      createdByName: json['created_by_name']?.toString() ?? '',
      currentProgress: _asInt(json['current_progress']),
      progressVelocity: _asDouble(json['progress_velocity']),
      checklistSummary: json['checklist_summary'] is Map<String, dynamic>
          ? ChecklistSummary.fromJson(
              json['checklist_summary'] as Map<String, dynamic>)
          : const ChecklistSummary(),
      totalTimeSpent: json['total_time_spent'] is Map<String, dynamic>
          ? TotalTimeSpent.fromJson(
              json['total_time_spent'] as Map<String, dynamic>)
          : const TotalTimeSpent(),
      commentsCount: _asInt(json['comments_count']),
      attachmentsCount: _asInt(json['attachments_count']),
      unreadMessagesCount: _asInt(json['unread_messages_count']),
      activeTimer: json['active_timer'] is Map<String, dynamic>
          ? TaskActiveTimer.fromJson(
              json['active_timer'] as Map<String, dynamic>)
          : null,
      checklistItems: checklistJson is List
          ? checklistJson
              .whereType<Map<String, dynamic>>()
              .map(ChecklistItemModel.fromJson)
              .toList()
          : const [],
      comments: commentsJson is List
          ? commentsJson
              .whereType<Map<String, dynamic>>()
              .map(TaskCommentModel.fromJson)
              .toList()
          : const [],
      conversations: conversationsJson is List
          ? conversationsJson
              .whereType<Map<String, dynamic>>()
              .map(TaskConversationModel.fromJson)
              .toList()
          : const [],
      directMessagePartner: partnerJson is Map<String, dynamic>
          ? DirectMessagePartnerModel.fromJson(partnerJson)
          : null,
      progressUpdates: progressJson is List
          ? progressJson
              .whereType<Map<String, dynamic>>()
              .map(TaskProgressUpdateModel.fromJson)
              .toList()
          : const [],
      attachments: attachmentsJson is List
          ? attachmentsJson
              .whereType<Map<String, dynamic>>()
              .map(TaskAttachmentModel.fromJson)
              .toList()
          : const [],
      timeEntries: timeEntriesJson is List
          ? timeEntriesJson
              .whereType<Map<String, dynamic>>()
              .map(TaskTimeEntryModel.fromJson)
              .toList()
          : const [],
    );
  }

  static String _humanize(String s) {
    if (s.isEmpty) return s;
    return s
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  @override
  List<Object?> get props => [
        id,
        uuid,
        title,
        description,
        status,
        priority,
        category,
        dueDate,
        isOverdue,
        isCurrentUserAssignee,
        isCurrentUserCreator,
        currentProgress,
        progressVelocity,
        checklistSummary,
        totalTimeSpent,
        commentsCount,
        attachmentsCount,
        unreadMessagesCount,
        activeTimer,
        checklistItems,
        comments,
        conversations,
        directMessagePartner,
        progressUpdates,
        attachments,
        timeEntries,
      ];
}

class GlobalActiveTimerResponse extends Equatable {
  final bool hasActiveTimer;
  final TaskActiveTimer? activeTimer;
  final TaskModel? task;

  const GlobalActiveTimerResponse({
    this.hasActiveTimer = false,
    this.activeTimer,
    this.task,
  });

  factory GlobalActiveTimerResponse.fromJson(Map<String, dynamic> json) {
    return GlobalActiveTimerResponse(
      hasActiveTimer: _asBool(json['has_active_timer']),
      activeTimer: json['active_timer'] is Map<String, dynamic>
          ? TaskActiveTimer.fromJson(
              json['active_timer'] as Map<String, dynamic>)
          : null,
      task: json['task'] is Map<String, dynamic>
          ? TaskModel.fromJson(json['task'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  List<Object?> get props => [hasActiveTimer, activeTimer, task];
}

class AiReportLogModel extends Equatable {
  final String uuid;
  final String executiveSummary;
  final String detectedIndustry;
  final List<Map<String, dynamic>> matchedUpdates;
  final List<Map<String, dynamic>> newItems;
  final String status;
  final String source;
  final String filename;
  final DateTime? createdAt;
  final bool isReverted;
  final bool isApplied;

  const AiReportLogModel({
    required this.uuid,
    this.executiveSummary = '',
    this.detectedIndustry = '',
    this.matchedUpdates = const [],
    this.newItems = const [],
    this.status = '',
    this.source = '',
    this.filename = '',
    this.createdAt,
    this.isReverted = false,
    this.isApplied = false,
  });

  factory AiReportLogModel.fromJson(Map<String, dynamic> json) {
    final matched = json['matched_updates'];
    final items = json['new_items'];
    final statusStr = (json['status'] ?? json['mode'] ?? '').toString();
    return AiReportLogModel(
      uuid: (json['uuid'] ?? json['id'] ?? '').toString(),
      executiveSummary: json['executive_summary']?.toString() ?? '',
      detectedIndustry: json['detected_industry']?.toString() ?? '',
      matchedUpdates: matched is List
          ? matched.whereType<Map<String, dynamic>>().toList()
          : const [],
      newItems: items is List
          ? items.whereType<Map<String, dynamic>>().toList()
          : const [],
      status: statusStr,
      source: json['source']?.toString() ?? '',
      filename: (json['filename'] ??
              json['file_name'] ??
              json['email_subject'] ??
              '')
          .toString(),
      createdAt: _asDate(json['created_at'] ?? json['applied_at']),
      isReverted: _asBool(json['is_reverted']) ||
          statusStr.toLowerCase() == 'reverted',
      isApplied: _asBool(json['is_applied']) ||
          statusStr.toLowerCase() == 'applied' ||
          statusStr.toLowerCase() == 'confirmed',
    );
  }

  @override
  List<Object?> get props => [
        uuid,
        executiveSummary,
        detectedIndustry,
        matchedUpdates,
        newItems,
        status,
        source,
        filename,
        createdAt,
        isReverted,
        isApplied,
      ];
}

class AiReportResult extends Equatable {
  final String? applySummary;
  final String? detail;
  final AiReportLogModel? log;
  final TaskModel? task;

  const AiReportResult({
    this.applySummary,
    this.detail,
    this.log,
    this.task,
  });

  factory AiReportResult.fromJson(Map<String, dynamic> json) {
    final summary = json['apply_summary'];
    return AiReportResult(
      applySummary: summary is String
          ? summary
          : summary is Map
              ? summary['message']?.toString() ?? summary.toString()
              : null,
      detail: json['detail']?.toString(),
      log: json['log'] is Map<String, dynamic>
          ? AiReportLogModel.fromJson(json['log'] as Map<String, dynamic>)
          : null,
      task: json['task'] is Map<String, dynamic>
          ? TaskModel.fromJson(json['task'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  List<Object?> get props => [applySummary, detail, log, task];
}
