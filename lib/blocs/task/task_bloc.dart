import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../core/utils/api_error.dart';
import '../../models/task_model.dart';
import '../../repositories/task_repository.dart';
import 'task_event.dart';
import 'task_state.dart';

class TaskBloc extends Bloc<TaskEvent, TaskState> {
  final TaskRepository _taskRepository;
  final SecureStorageService _storage;

  TaskBloc({
    TaskRepository? taskRepository,
    SecureStorageService? storage,
  })  : _taskRepository = taskRepository ?? TaskRepository(),
        _storage = storage ?? SecureStorageService(),
        super(const TaskState()) {
    on<LoadTasksEvent>(_onLoadTasks);
    on<RefreshActiveTimerEvent>(_onRefreshActiveTimer);
    on<LoadTaskDetailEvent>(_onLoadTaskDetail);
    on<ClearSelectedTaskEvent>(_onClearSelectedTask);
    on<UpdateTaskStatusEvent>(_onUpdateTaskStatus);
    on<ToggleChecklistItemEvent>(_onToggleChecklistItem);
    on<UpdateChecklistItemEvent>(_onUpdateChecklistItem);
    on<AddChecklistItemEvent>(_onAddChecklistItem);
    on<RemoveChecklistItemEvent>(_onRemoveChecklistItem);
    on<AddTaskProgressEvent>(_onAddProgress);
    on<StartTaskTimerEvent>(_onStartTimer);
    on<StopTaskTimerEvent>(_onStopTimer);
    on<LogManualTaskTimeEvent>(_onLogManualTime);
    on<UploadTaskAttachmentEvent>(_onUploadAttachment);
    on<AddTaskCommentEvent>(_onAddComment);
    on<SendTaskMessageEvent>(_onSendMessage);
    on<MarkTaskMessagesReadEvent>(_onMarkMessagesRead);
    on<LoadAiReportLogsEvent>(_onLoadAiReportLogs);
    on<ProcessAiReportFileEvent>(_onProcessAiReportFile);
    on<ProcessAiReportTextEvent>(_onProcessAiReportText);
    on<ProcessAiReportAttachmentEvent>(_onProcessAiReportAttachment);
    on<ConfirmAiReportEvent>(_onConfirmAiReport);
    on<RevertAiReportEvent>(_onRevertAiReport);
    on<ClearAiPreviewEvent>(_onClearAiPreview);
    on<ClearTaskFeedbackEvent>(_onClearFeedback);
  }

  Future<(String, int?)> _resolveContext({
    String? workspaceSlug,
    int? entityId,
  }) async {
    final slug = workspaceSlug ??
        state.activeWorkspaceSlug ??
        await _storage.getActiveWorkspace();
    if (slug == null || slug.isEmpty) {
      throw StateError('No active workspace selected. Please sign in again.');
    }
    final eid = entityId ??
        state.activeEntityId ??
        await _storage.getActiveEntityId();
    return (slug, eid);
  }

  List<TaskModel> _replaceTaskInList(TaskModel updated) {
    final exists = state.tasks.any((t) => t.id == updated.id);
    if (!exists) return state.tasks;
    return state.tasks.map((t) => t.id == updated.id ? updated : t).toList();
  }

  Future<void> _onLoadTasks(
    LoadTasksEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext(
      workspaceSlug: event.workspaceSlug,
      entityId: event.entityId,
    );

    final origin = event.origin ?? state.originFilter;
    final status = event.status == '__all__'
        ? null
        : (event.status ?? state.statusFilter);
    final priority = event.priority == '__all__'
        ? null
        : (event.priority ?? state.priorityFilter);
    final search = event.search ?? state.searchQuery;
    final ordering = event.ordering ?? state.ordering;

    emit(state.copyWith(
      isLoadingList: !event.silent,
      activeWorkspaceSlug: slug,
      activeEntityId: entityId,
      originFilter: origin,
      statusFilter: status,
      priorityFilter: priority,
      searchQuery: search,
      ordering: ordering,
      errorTitle: null,
      errorMessage: null,
    ));

    try {
      final results = await Future.wait([
        _taskRepository.getTasks(
          slug,
          entityId: entityId,
          origin: origin == 'all' ? null : origin,
          status: status,
          priority: priority,
          search: search,
          ordering: ordering,
        ),
        _taskRepository.getActiveTimer(slug, entityId: entityId),
      ]);

      emit(state.copyWith(
        isLoadingList: false,
        tasks: results[0] as List<TaskModel>,
        globalActiveTimer: results[1] as GlobalActiveTimerResponse,
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not load tasks');
      emit(state.copyWith(
        isLoadingList: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onRefreshActiveTimer(
    RefreshActiveTimerEvent event,
    Emitter<TaskState> emit,
  ) async {
    try {
      final (slug, entityId) = await _resolveContext();
      final timer =
          await _taskRepository.getActiveTimer(slug, entityId: entityId);
      emit(state.copyWith(globalActiveTimer: timer));
    } catch (_) {}
  }

  Future<void> _onLoadTaskDetail(
    LoadTaskDetailEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    if (!event.silent) {
      emit(state.copyWith(
        isLoadingDetail: true,
        errorTitle: null,
        errorMessage: null,
      ));
    }
    try {
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isLoadingDetail: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
      ));
    } catch (e) {
      if (!event.silent) {
        final err = describeApiError(e, fallbackTitle: 'Could not load task');
        emit(state.copyWith(
          isLoadingDetail: false,
          errorTitle: err.title,
          errorMessage: err.message,
        ));
      }
    }
  }

  void _onClearSelectedTask(
    ClearSelectedTaskEvent event,
    Emitter<TaskState> emit,
  ) {
    emit(state.copyWith(
      selectedTask: null,
      aiPreviewResult: null,
      duplicateWarningLogUuid: null,
      aiLogs: const [],
    ));
  }

  Future<void> _onUpdateTaskStatus(
    UpdateTaskStatusEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      final updated = await _taskRepository.updateTaskStatus(
        slug,
        event.taskId,
        status: event.status,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: updated,
        tasks: _replaceTaskInList(updated),
        successMessage: 'Status updated to ${updated.statusDisplay}.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Status update failed');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onToggleChecklistItem(
    ToggleChecklistItemEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      final updated = await _taskRepository.toggleChecklistItem(
        slug,
        event.taskId,
        itemId: event.itemId,
        completed: event.completed,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: updated,
        tasks: _replaceTaskInList(updated),
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not update step');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onUpdateChecklistItem(
    UpdateChecklistItemEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      final updated = await _taskRepository.updateChecklistItem(
        slug,
        event.taskId,
        itemId: event.itemId,
        executionNotes: event.executionNotes,
        proofUrl: event.proofUrl,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: updated,
        tasks: _replaceTaskInList(updated),
        successMessage: 'Checklist step updated.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not update step');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onAddChecklistItem(
    AddChecklistItemEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      final updated = await _taskRepository.addChecklistItem(
        slug,
        event.taskId,
        title: event.title,
        description: event.description,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: updated,
        tasks: _replaceTaskInList(updated),
        successMessage: 'Checklist step added.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not add step');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onRemoveChecklistItem(
    RemoveChecklistItemEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      final updated = await _taskRepository.removeChecklistItem(
        slug,
        event.taskId,
        itemId: event.itemId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: updated,
        tasks: _replaceTaskInList(updated),
        successMessage: 'Checklist step removed.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not remove step');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onAddProgress(
    AddTaskProgressEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.addProgressUpdate(
        slug,
        event.taskId,
        percentage: event.percentage,
        note: event.note,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Progress updated to ${event.percentage}%.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Progress update failed');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onStartTimer(
    StartTaskTimerEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.startTimer(
        slug,
        event.taskId,
        description: event.description,
        entityId: entityId,
      );
      final results = await Future.wait([
        _taskRepository.getTaskDetail(slug, event.taskId, entityId: entityId),
        _taskRepository.getActiveTimer(slug, entityId: entityId),
      ]);
      final detail = results[0] as TaskModel;
      final active = results[1] as GlobalActiveTimerResponse;
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        globalActiveTimer: active,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Task timer started.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not start timer');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onStopTimer(
    StopTaskTimerEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.stopTimer(
        slug,
        event.taskId,
        timeEntryId: event.timeEntryId,
        description: event.description,
        entityId: entityId,
      );
      final results = await Future.wait([
        _taskRepository.getTaskDetail(slug, event.taskId, entityId: entityId),
        _taskRepository.getActiveTimer(slug, entityId: entityId),
      ]);
      final detail = results[0] as TaskModel;
      final active = results[1] as GlobalActiveTimerResponse;
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        globalActiveTimer: active,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Task timer stopped and logged.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not stop timer');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onLogManualTime(
    LogManualTaskTimeEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.logManualTime(
        slug,
        event.taskId,
        startTime: event.startTime,
        endTime: event.endTime,
        description: event.description,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Manual time logged.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not log time');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onUploadAttachment(
    UploadTaskAttachmentEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.uploadAttachment(
        slug,
        event.taskId,
        filePath: event.filePath,
        fileName: event.fileName,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Attachment uploaded.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Upload failed');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onAddComment(
    AddTaskCommentEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.addComment(
        slug,
        event.taskId,
        content: event.content,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
        successMessage: 'Comment posted.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not post comment');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onSendMessage(
    SendTaskMessageEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isUpdating: true, errorTitle: null, errorMessage: null));
    try {
      await _taskRepository.sendMessage(
        slug,
        event.taskId,
        receiverId: event.receiverId,
        message: event.message,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        isUpdating: false,
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Could not send message');
      emit(state.copyWith(
        isUpdating: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onMarkMessagesRead(
    MarkTaskMessagesReadEvent event,
    Emitter<TaskState> emit,
  ) async {
    try {
      final (slug, entityId) = await _resolveContext();
      await _taskRepository.markAllMessagesRead(
        slug,
        event.taskId,
        entityId: entityId,
      );
      final detail = await _taskRepository.getTaskDetail(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(
        selectedTask: detail,
        tasks: _replaceTaskInList(detail),
      ));
    } catch (_) {}
  }

  Future<void> _onLoadAiReportLogs(
    LoadAiReportLogsEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(isLoadingLogs: true));
    try {
      final logs = await _taskRepository.getAiReportLogs(
        slug,
        event.taskId,
        entityId: entityId,
      );
      emit(state.copyWith(isLoadingLogs: false, aiLogs: logs));
    } catch (_) {
      emit(state.copyWith(isLoadingLogs: false));
    }
  }

  Future<void> _handleAiProcess(
    String taskId,
    String mode,
    Future<AiReportResult> Function(String slug, int? entityId) call,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(
      isProcessingReport: true,
      errorTitle: null,
      errorMessage: null,
      duplicateWarningLogUuid: null,
      successMessage: null,
    ));
    try {
      final result = await call(slug, entityId);
      final logs = await _taskRepository
          .getAiReportLogs(slug, taskId, entityId: entityId)
          .catchError((_) => state.aiLogs);

      if (mode == 'apply') {
        emit(state.copyWith(
          isProcessingReport: false,
          aiPreviewResult: null,
          selectedTask: result.task ?? state.selectedTask,
          tasks: result.task != null
              ? _replaceTaskInList(result.task!)
              : state.tasks,
          aiLogs: logs,
          successMessage:
              result.applySummary ?? 'AI report applied to task checklist.',
        ));
      } else {
        emit(state.copyWith(
          isProcessingReport: false,
          aiPreviewResult: result,
          selectedTask: result.task ?? state.selectedTask,
          aiLogs: logs,
          successMessage: 'AI preview ready. Review and confirm below.',
        ));
      }
    } on AiReportConflictException catch (e) {
      emit(state.copyWith(
        isProcessingReport: false,
        duplicateWarningLogUuid: e.duplicateLogUuid,
        errorTitle: 'Already extracted',
        errorMessage: e.message,
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'AI processing failed');
      emit(state.copyWith(
        isProcessingReport: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onProcessAiReportFile(
    ProcessAiReportFileEvent event,
    Emitter<TaskState> emit,
  ) async {
    await _handleAiProcess(
      event.taskId,
      event.mode,
      (slug, entityId) => _taskRepository.aiProcessReportFile(
        slug,
        event.taskId,
        filePath: event.filePath,
        fileName: event.fileName,
        mode: event.mode,
        saveAsAttachment: event.saveAsAttachment,
        autoSyncProgress: event.autoSyncProgress,
        reportText: event.reportText,
        entityId: entityId,
      ),
      emit,
    );
  }

  Future<void> _onProcessAiReportText(
    ProcessAiReportTextEvent event,
    Emitter<TaskState> emit,
  ) async {
    await _handleAiProcess(
      event.taskId,
      event.mode,
      (slug, entityId) => _taskRepository.aiProcessReportText(
        slug,
        event.taskId,
        reportText: event.reportText,
        emailSubject: event.emailSubject,
        mode: event.mode,
        autoSyncProgress: event.autoSyncProgress,
        entityId: entityId,
      ),
      emit,
    );
  }

  Future<void> _onProcessAiReportAttachment(
    ProcessAiReportAttachmentEvent event,
    Emitter<TaskState> emit,
  ) async {
    await _handleAiProcess(
      event.taskId,
      event.mode,
      (slug, entityId) => _taskRepository.aiProcessReportAttachment(
        slug,
        event.taskId,
        attachmentId: event.attachmentId,
        mode: event.mode,
        autoSyncProgress: event.autoSyncProgress,
        entityId: entityId,
      ),
      emit,
    );
  }

  Future<void> _onConfirmAiReport(
    ConfirmAiReportEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(
      isProcessingReport: true,
      errorTitle: null,
      errorMessage: null,
    ));
    try {
      final result = await _taskRepository.aiConfirmReport(
        slug,
        event.taskId,
        logUuid: event.logUuid,
        selectedUpdateIds: event.selectedUpdateIds,
        selectedNewIndices: event.selectedNewIndices,
        editedUpdates: event.editedUpdates,
        editedNewItems: event.editedNewItems,
        autoSyncProgress: event.autoSyncProgress,
        attachmentId: event.attachmentId,
        entityId: entityId,
      );
      final logs = await _taskRepository
          .getAiReportLogs(slug, event.taskId, entityId: entityId)
          .catchError((_) => state.aiLogs);
      emit(state.copyWith(
        isProcessingReport: false,
        aiPreviewResult: null,
        selectedTask: result.task ?? state.selectedTask,
        tasks: result.task != null
            ? _replaceTaskInList(result.task!)
            : state.tasks,
        aiLogs: logs,
        successMessage:
            result.applySummary ?? 'AI changes applied successfully.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Confirm failed');
      emit(state.copyWith(
        isProcessingReport: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  Future<void> _onRevertAiReport(
    RevertAiReportEvent event,
    Emitter<TaskState> emit,
  ) async {
    final (slug, entityId) = await _resolveContext();
    emit(state.copyWith(
      isProcessingReport: true,
      errorTitle: null,
      errorMessage: null,
    ));
    try {
      final result = await _taskRepository.aiRevertReport(
        slug,
        event.taskId,
        logUuid: event.logUuid,
        entityId: entityId,
      );
      final logs = await _taskRepository
          .getAiReportLogs(slug, event.taskId, entityId: entityId)
          .catchError((_) => state.aiLogs);
      emit(state.copyWith(
        isProcessingReport: false,
        selectedTask: result.task ?? state.selectedTask,
        tasks: result.task != null
            ? _replaceTaskInList(result.task!)
            : state.tasks,
        aiLogs: logs,
        successMessage: result.detail ?? 'AI import reverted successfully.',
      ));
    } catch (e) {
      final err = describeApiError(e, fallbackTitle: 'Revert failed');
      emit(state.copyWith(
        isProcessingReport: false,
        errorTitle: err.title,
        errorMessage: err.message,
      ));
    }
  }

  void _onClearAiPreview(
    ClearAiPreviewEvent event,
    Emitter<TaskState> emit,
  ) {
    emit(state.copyWith(
      aiPreviewResult: null,
      duplicateWarningLogUuid: null,
    ));
  }

  void _onClearFeedback(
    ClearTaskFeedbackEvent event,
    Emitter<TaskState> emit,
  ) {
    emit(state.copyWith(
      errorTitle: null,
      errorMessage: null,
      successMessage: null,
    ));
  }
}
