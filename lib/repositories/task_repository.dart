import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_storage_service.dart';
import '../models/task_model.dart';

class AiReportConflictException implements Exception {
  final String message;
  final String? duplicateLogUuid;
  const AiReportConflictException(this.message, {this.duplicateLogUuid});

  @override
  String toString() => message;
}

class TaskRepository {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  TaskRepository({
    ApiClient? apiClient,
    SecureStorageService? storage,
  })  : _storage = storage ?? SecureStorageService(),
        _apiClient = apiClient ?? ApiClient(storageService: storage);

  ApiClient get apiClient => _apiClient;
  SecureStorageService get storage => _storage;

  Options _buildOptions(
    int? entityId, {
    bool isMultipart = false,
    bool isAiCall = false,
  }) {
    final headers = <String, dynamic>{};
    if (entityId != null) {
      headers['X-Entity-Id'] = entityId.toString();
    }
    if (isAiCall) {
      headers['X-Client-Source'] = 'mobile-app';
      if (!kIsWeb) {
        if (Platform.isAndroid) {
          headers['X-Device-Platform'] = 'android';
        } else if (Platform.isIOS) {
          headers['X-Device-Platform'] = 'ios';
        }
      }
      headers['X-App-Version'] = '1.0.0';
    }
    return Options(
      headers: headers.isEmpty ? null : headers,
      contentType: isMultipart ? Headers.multipartFormDataContentType : null,
    );
  }

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map<String, dynamic>) {
      if (data['results'] is List) return data['results'] as List;
      if (data['logs'] is List) return data['logs'] as List;
    }
    return const [];
  }

  // ── 1. Assigned Tasks ───────────────────────────────────────────────────

  Future<List<TaskModel>> getTasks(
    String workspaceSlug, {
    int? entityId,
    String? origin = 'my_assigned',
    String? status,
    String? priority,
    String? category,
    String? search,
    String? ordering,
  }) async {
    final query = <String, dynamic>{};
    if (origin != null && origin.isNotEmpty) query['origin'] = origin;
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (priority != null && priority.isNotEmpty) query['priority'] = priority;
    if (category != null && category.isNotEmpty) query['category'] = category;
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (ordering != null && ordering.isNotEmpty) query['ordering'] = ordering;

    final response = await _apiClient.get(
      AppConstants.tasks(workspaceSlug),
      queryParameters: query.isEmpty ? null : query,
      options: _buildOptions(entityId),
    );

    final list = _extractList(response.data);
    return list
        .whereType<Map<String, dynamic>>()
        .map(TaskModel.fromJson)
        .toList();
  }

  Future<GlobalActiveTimerResponse> getActiveTimer(
    String workspaceSlug, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.tasksActiveTimer(workspaceSlug),
      options: _buildOptions(entityId),
    );
    if (response.data is Map<String, dynamic>) {
      return GlobalActiveTimerResponse.fromJson(
          response.data as Map<String, dynamic>);
    }
    return const GlobalActiveTimerResponse();
  }

  // ── 2. Task Tracking & Timer ────────────────────────────────────────────

  Future<TaskModel> getTaskDetail(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskDetail(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TaskModel> updateTaskStatus(
    String workspaceSlug,
    String taskId, {
    required String status,
    int? entityId,
  }) async {
    final response = await _apiClient.patch(
      AppConstants.taskUpdateStatus(workspaceSlug, taskId),
      data: {'status': status},
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TaskModel> toggleChecklistItem(
    String workspaceSlug,
    String taskId, {
    required String itemId,
    required bool completed,
    int? entityId,
  }) async {
    final response = await _apiClient.patch(
      AppConstants.taskChecklist(workspaceSlug, taskId),
      data: {
        'action': 'toggle',
        'item_id': itemId,
        'completed': completed,
      },
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TaskModel> updateChecklistItem(
    String workspaceSlug,
    String taskId, {
    required String itemId,
    String? executionNotes,
    String? proofUrl,
    int? entityId,
  }) async {
    final payload = <String, dynamic>{
      'action': 'update',
      'item_id': itemId,
    };
    if (executionNotes != null) payload['execution_notes'] = executionNotes;
    if (proofUrl != null) payload['proof_url'] = proofUrl;

    final response = await _apiClient.patch(
      AppConstants.taskChecklist(workspaceSlug, taskId),
      data: payload,
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TaskModel> addChecklistItem(
    String workspaceSlug,
    String taskId, {
    required String title,
    String? description,
    int? entityId,
  }) async {
    final payload = <String, dynamic>{
      'action': 'add',
      'title': title,
    };
    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }

    final response = await _apiClient.patch(
      AppConstants.taskChecklist(workspaceSlug, taskId),
      data: payload,
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TaskModel> removeChecklistItem(
    String workspaceSlug,
    String taskId, {
    required String itemId,
    int? entityId,
  }) async {
    final response = await _apiClient.patch(
      AppConstants.taskChecklist(workspaceSlug, taskId),
      data: {
        'action': 'remove',
        'item_id': itemId,
      },
      options: _buildOptions(entityId),
    );
    return TaskModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<TaskProgressUpdateModel>> getProgressUpdates(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskProgress(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(TaskProgressUpdateModel.fromJson)
        .toList();
  }

  Future<void> addProgressUpdate(
    String workspaceSlug,
    String taskId, {
    required int percentage,
    String? note,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskProgress(workspaceSlug, taskId),
      data: {
        'percentage': percentage,
        'note': note ?? '',
      },
      options: _buildOptions(entityId),
    );
  }

  Future<List<TaskTimeEntryModel>> getTimeEntries(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskTimeEntries(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(TaskTimeEntryModel.fromJson)
        .toList();
  }

  Future<void> startTimer(
    String workspaceSlug,
    String taskId, {
    String? description,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskTimeEntries(workspaceSlug, taskId),
      data: {
        'start_time': DateTime.now().toUtc().toIso8601String(),
        'description': description?.trim().isNotEmpty == true
            ? description!.trim()
            : 'Working on task',
        'is_manual': false,
      },
      options: _buildOptions(entityId),
    );
  }

  Future<void> stopTimer(
    String workspaceSlug,
    String taskId, {
    required int timeEntryId,
    String? description,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskStopTimeEntry(workspaceSlug, taskId, timeEntryId),
      data: {
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
      options: _buildOptions(entityId),
    );
  }

  Future<void> logManualTime(
    String workspaceSlug,
    String taskId, {
    required DateTime startTime,
    required DateTime endTime,
    String? description,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskTimeEntries(workspaceSlug, taskId),
      data: {
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime.toUtc().toIso8601String(),
        'is_manual': true,
        'description': description?.trim().isNotEmpty == true
            ? description!.trim()
            : 'Manual time log',
      },
      options: _buildOptions(entityId),
    );
  }

  Future<List<TaskAttachmentModel>> getAttachments(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskAttachments(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(TaskAttachmentModel.fromJson)
        .toList();
  }

  Future<TaskAttachmentModel> uploadAttachment(
    String workspaceSlug,
    String taskId, {
    required String filePath,
    required String fileName,
    int? entityId,
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });

    final response = await _apiClient.post(
      AppConstants.taskAttachments(workspaceSlug, taskId),
      data: formData,
      options: _buildOptions(entityId, isMultipart: true),
    );

    if (response.data is Map<String, dynamic>) {
      return TaskAttachmentModel.fromJson(
          response.data as Map<String, dynamic>);
    }
    return TaskAttachmentModel(id: 0, filename: fileName);
  }

  Future<List<TaskCommentModel>> getComments(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskComments(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(TaskCommentModel.fromJson)
        .toList();
  }

  Future<void> addComment(
    String workspaceSlug,
    String taskId, {
    required String content,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskComments(workspaceSlug, taskId),
      data: {'content': content.trim()},
      options: _buildOptions(entityId),
    );
  }

  Future<List<TaskConversationModel>> getConversations(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskConversations(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(TaskConversationModel.fromJson)
        .toList();
  }

  Future<void> sendMessage(
    String workspaceSlug,
    String taskId, {
    required int receiverId,
    required String message,
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskConversations(workspaceSlug, taskId),
      data: {
        'receiver_id': receiverId,
        'message': message.trim(),
      },
      options: _buildOptions(entityId),
    );
  }

  Future<void> markAllMessagesRead(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    await _apiClient.post(
      AppConstants.taskMarkConversationsRead(workspaceSlug, taskId),
      options: _buildOptions(entityId),
    );
  }

  // ── 3. AI Report-to-Checklist ───────────────────────────────────────────

  AiReportConflictException? _parseConflict(DioException e) {
    if (e.response?.statusCode == 409) {
      final data = e.response?.data;
      String? dupUuid;
      String message = 'This report was already processed and applied.';
      if (data is Map) {
        if (data['detail'] is String && (data['detail'] as String).isNotEmpty) {
          message = data['detail'] as String;
        } else if (data['message'] is String &&
            (data['message'] as String).isNotEmpty) {
          message = data['message'] as String;
        }
        final warning = data['duplicate_warning'];
        if (warning is Map && warning['log_uuid'] != null) {
          dupUuid = warning['log_uuid'].toString();
        }
      }
      return AiReportConflictException(message, duplicateLogUuid: dupUuid);
    }
    return null;
  }

  Future<AiReportResult> aiProcessReportFile(
    String workspaceSlug,
    String taskId, {
    required String filePath,
    required String fileName,
    String mode = 'preview',
    bool saveAsAttachment = true,
    bool autoSyncProgress = true,
    String? reportText,
    int? entityId,
  }) async {
    try {
      final map = <String, dynamic>{
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
        'mode': mode,
        'save_as_attachment': saveAsAttachment.toString(),
        'auto_sync_progress': autoSyncProgress.toString(),
        'source': 'mobile',
      };
      if (reportText != null && reportText.trim().isNotEmpty) {
        map['report_text'] = reportText.trim();
      }
      final response = await _apiClient.post(
        AppConstants.taskAiProcessReport(workspaceSlug, taskId),
        data: FormData.fromMap(map),
        options: _buildOptions(entityId, isMultipart: true, isAiCall: true),
      );
      return AiReportResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final conflict = _parseConflict(e);
      if (conflict != null) throw conflict;
      rethrow;
    }
  }

  Future<AiReportResult> aiProcessReportText(
    String workspaceSlug,
    String taskId, {
    required String reportText,
    String? emailSubject,
    String mode = 'preview',
    bool autoSyncProgress = true,
    int? entityId,
  }) async {
    try {
      final response = await _apiClient.post(
        AppConstants.taskAiProcessReport(workspaceSlug, taskId),
        data: {
          'report_text': reportText.trim(),
          if (emailSubject != null && emailSubject.trim().isNotEmpty)
            'email_subject': emailSubject.trim(),
          'mode': mode,
          'auto_sync_progress': autoSyncProgress,
          'source': 'mobile',
        },
        options: _buildOptions(entityId, isAiCall: true),
      );
      return AiReportResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final conflict = _parseConflict(e);
      if (conflict != null) throw conflict;
      rethrow;
    }
  }

  Future<AiReportResult> aiProcessReportAttachment(
    String workspaceSlug,
    String taskId, {
    required int attachmentId,
    String mode = 'preview',
    bool autoSyncProgress = true,
    int? entityId,
  }) async {
    try {
      final response = await _apiClient.post(
        AppConstants.taskAiProcessReport(workspaceSlug, taskId),
        data: {
          'attachment_id': attachmentId,
          'mode': mode,
          'auto_sync_progress': autoSyncProgress,
          'source': 'mobile',
        },
        options: _buildOptions(entityId, isAiCall: true),
      );
      return AiReportResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final conflict = _parseConflict(e);
      if (conflict != null) throw conflict;
      rethrow;
    }
  }

  Future<AiReportResult> aiConfirmReport(
    String workspaceSlug,
    String taskId, {
    required String logUuid,
    required List<String> selectedUpdateIds,
    required List<int> selectedNewIndices,
    Map<String, dynamic> editedUpdates = const {},
    Map<String, dynamic> editedNewItems = const {},
    bool autoSyncProgress = true,
    int? attachmentId,
    int? entityId,
  }) async {
    final payload = <String, dynamic>{
      'selected_update_ids': selectedUpdateIds,
      'selected_new_indices': selectedNewIndices,
      'edited_updates': editedUpdates,
      'edited_new_items': editedNewItems,
      'auto_sync_progress': autoSyncProgress,
      if (attachmentId != null) 'attachment_id': attachmentId,
    };

    final response = await _apiClient.post(
      AppConstants.taskAiConfirmReport(workspaceSlug, taskId, logUuid),
      data: payload,
      options: _buildOptions(entityId, isAiCall: true),
    );
    return AiReportResult.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AiReportResult> aiRevertReport(
    String workspaceSlug,
    String taskId, {
    required String logUuid,
    int? entityId,
  }) async {
    final response = await _apiClient.post(
      AppConstants.taskAiRevertReport(workspaceSlug, taskId, logUuid),
      options: _buildOptions(entityId, isAiCall: true),
    );
    return AiReportResult.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<AiReportLogModel>> getAiReportLogs(
    String workspaceSlug,
    String taskId, {
    int? entityId,
  }) async {
    final response = await _apiClient.get(
      AppConstants.taskAiReportLogs(workspaceSlug, taskId),
      options: _buildOptions(entityId, isAiCall: true),
    );
    return _extractList(response.data)
        .whereType<Map<String, dynamic>>()
        .map(AiReportLogModel.fromJson)
        .toList();
  }
}
