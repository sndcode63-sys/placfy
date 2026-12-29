import 'package:equatable/equatable.dart';

abstract class TaskEvent extends Equatable {
  const TaskEvent();
  @override
  List<Object?> get props => [];
}

class LoadTasksEvent extends TaskEvent {
  final String? workspaceSlug;
  final int? entityId;
  final String? origin;
  final String? status;
  final String? priority;
  final String? search;
  final String? ordering;
  final bool silent;

  const LoadTasksEvent({
    this.workspaceSlug,
    this.entityId,
    this.origin,
    this.status,
    this.priority,
    this.search,
    this.ordering,
    this.silent = false,
  });

  @override
  List<Object?> get props => [
        workspaceSlug,
        entityId,
        origin,
        status,
        priority,
        search,
        ordering,
        silent,
      ];
}

class RefreshActiveTimerEvent extends TaskEvent {
  const RefreshActiveTimerEvent();
}

class LoadTaskDetailEvent extends TaskEvent {
  final String taskId;
  final bool silent;

  const LoadTaskDetailEvent({required this.taskId, this.silent = false});

  @override
  List<Object?> get props => [taskId, silent];
}

class ClearSelectedTaskEvent extends TaskEvent {
  const ClearSelectedTaskEvent();
}

class UpdateTaskStatusEvent extends TaskEvent {
  final String taskId;
  final String status;

  const UpdateTaskStatusEvent({required this.taskId, required this.status});

  @override
  List<Object?> get props => [taskId, status];
}

class ToggleChecklistItemEvent extends TaskEvent {
  final String taskId;
  final String itemId;
  final bool completed;

  const ToggleChecklistItemEvent({
    required this.taskId,
    required this.itemId,
    required this.completed,
  });

  @override
  List<Object?> get props => [taskId, itemId, completed];
}

class UpdateChecklistItemEvent extends TaskEvent {
  final String taskId;
  final String itemId;
  final String? executionNotes;
  final String? proofUrl;

  const UpdateChecklistItemEvent({
    required this.taskId,
    required this.itemId,
    this.executionNotes,
    this.proofUrl,
  });

  @override
  List<Object?> get props => [taskId, itemId, executionNotes, proofUrl];
}

class AddChecklistItemEvent extends TaskEvent {
  final String taskId;
  final String title;
  final String? description;

  const AddChecklistItemEvent({
    required this.taskId,
    required this.title,
    this.description,
  });

  @override
  List<Object?> get props => [taskId, title, description];
}

class RemoveChecklistItemEvent extends TaskEvent {
  final String taskId;
  final String itemId;

  const RemoveChecklistItemEvent({required this.taskId, required this.itemId});

  @override
  List<Object?> get props => [taskId, itemId];
}

class AddTaskProgressEvent extends TaskEvent {
  final String taskId;
  final int percentage;
  final String? note;

  const AddTaskProgressEvent({
    required this.taskId,
    required this.percentage,
    this.note,
  });

  @override
  List<Object?> get props => [taskId, percentage, note];
}

class StartTaskTimerEvent extends TaskEvent {
  final String taskId;
  final String? description;

  const StartTaskTimerEvent({required this.taskId, this.description});

  @override
  List<Object?> get props => [taskId, description];
}

class StopTaskTimerEvent extends TaskEvent {
  final String taskId;
  final int timeEntryId;
  final String? description;

  const StopTaskTimerEvent({
    required this.taskId,
    required this.timeEntryId,
    this.description,
  });

  @override
  List<Object?> get props => [taskId, timeEntryId, description];
}

class LogManualTaskTimeEvent extends TaskEvent {
  final String taskId;
  final DateTime startTime;
  final DateTime endTime;
  final String? description;

  const LogManualTaskTimeEvent({
    required this.taskId,
    required this.startTime,
    required this.endTime,
    this.description,
  });

  @override
  List<Object?> get props => [taskId, startTime, endTime, description];
}

class UploadTaskAttachmentEvent extends TaskEvent {
  final String taskId;
  final String filePath;
  final String fileName;

  const UploadTaskAttachmentEvent({
    required this.taskId,
    required this.filePath,
    required this.fileName,
  });

  @override
  List<Object?> get props => [taskId, filePath, fileName];
}

class AddTaskCommentEvent extends TaskEvent {
  final String taskId;
  final String content;

  const AddTaskCommentEvent({required this.taskId, required this.content});

  @override
  List<Object?> get props => [taskId, content];
}

class SendTaskMessageEvent extends TaskEvent {
  final String taskId;
  final int receiverId;
  final String message;

  const SendTaskMessageEvent({
    required this.taskId,
    required this.receiverId,
    required this.message,
  });

  @override
  List<Object?> get props => [taskId, receiverId, message];
}

class MarkTaskMessagesReadEvent extends TaskEvent {
  final String taskId;

  const MarkTaskMessagesReadEvent({required this.taskId});

  @override
  List<Object?> get props => [taskId];
}

class LoadAiReportLogsEvent extends TaskEvent {
  final String taskId;
  const LoadAiReportLogsEvent({required this.taskId});

  @override
  List<Object?> get props => [taskId];
}

class ProcessAiReportFileEvent extends TaskEvent {
  final String taskId;
  final String filePath;
  final String fileName;
  final String mode;
  final bool saveAsAttachment;
  final bool autoSyncProgress;
  final String? reportText;

  const ProcessAiReportFileEvent({
    required this.taskId,
    required this.filePath,
    required this.fileName,
    this.mode = 'preview',
    this.saveAsAttachment = true,
    this.autoSyncProgress = true,
    this.reportText,
  });

  @override
  List<Object?> get props => [
        taskId,
        filePath,
        fileName,
        mode,
        saveAsAttachment,
        autoSyncProgress,
        reportText,
      ];
}

class ProcessAiReportTextEvent extends TaskEvent {
  final String taskId;
  final String reportText;
  final String? emailSubject;
  final String mode;
  final bool autoSyncProgress;

  const ProcessAiReportTextEvent({
    required this.taskId,
    required this.reportText,
    this.emailSubject,
    this.mode = 'preview',
    this.autoSyncProgress = true,
  });

  @override
  List<Object?> get props =>
      [taskId, reportText, emailSubject, mode, autoSyncProgress];
}

class ProcessAiReportAttachmentEvent extends TaskEvent {
  final String taskId;
  final int attachmentId;
  final String mode;
  final bool autoSyncProgress;

  const ProcessAiReportAttachmentEvent({
    required this.taskId,
    required this.attachmentId,
    this.mode = 'preview',
    this.autoSyncProgress = true,
  });

  @override
  List<Object?> get props => [taskId, attachmentId, mode, autoSyncProgress];
}

class ConfirmAiReportEvent extends TaskEvent {
  final String taskId;
  final String logUuid;
  final List<String> selectedUpdateIds;
  final List<int> selectedNewIndices;
  final Map<String, dynamic> editedUpdates;
  final Map<String, dynamic> editedNewItems;
  final bool autoSyncProgress;
  final int? attachmentId;

  const ConfirmAiReportEvent({
    required this.taskId,
    required this.logUuid,
    required this.selectedUpdateIds,
    required this.selectedNewIndices,
    this.editedUpdates = const {},
    this.editedNewItems = const {},
    this.autoSyncProgress = true,
    this.attachmentId,
  });

  @override
  List<Object?> get props => [
        taskId,
        logUuid,
        selectedUpdateIds,
        selectedNewIndices,
        editedUpdates,
        editedNewItems,
        autoSyncProgress,
        attachmentId,
      ];
}

class RevertAiReportEvent extends TaskEvent {
  final String taskId;
  final String logUuid;

  const RevertAiReportEvent({required this.taskId, required this.logUuid});

  @override
  List<Object?> get props => [taskId, logUuid];
}

class ClearAiPreviewEvent extends TaskEvent {
  const ClearAiPreviewEvent();
}

class ClearTaskFeedbackEvent extends TaskEvent {
  const ClearTaskFeedbackEvent();
}
