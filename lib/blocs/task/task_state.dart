import 'package:equatable/equatable.dart';
import '../../models/task_model.dart';

const _sentinel = Object();

class TaskState extends Equatable {
  final List<TaskModel> tasks;
  final GlobalActiveTimerResponse globalActiveTimer;
  final TaskModel? selectedTask;
  final List<AiReportLogModel> aiLogs;
  final AiReportResult? aiPreviewResult;
  final String? duplicateWarningLogUuid;

  final bool isLoadingList;
  final bool isLoadingDetail;
  final bool isUpdating;
  final bool isProcessingReport;
  final bool isLoadingLogs;

  final String? activeWorkspaceSlug;
  final int? activeEntityId;

  // Filters
  final String originFilter;
  final String? statusFilter;
  final String? priorityFilter;
  final String searchQuery;
  final String ordering;

  // Transient feedback
  final String? errorTitle;
  final String? errorMessage;
  final String? successMessage;

  const TaskState({
    this.tasks = const [],
    this.globalActiveTimer = const GlobalActiveTimerResponse(),
    this.selectedTask,
    this.aiLogs = const [],
    this.aiPreviewResult,
    this.duplicateWarningLogUuid,
    this.isLoadingList = false,
    this.isLoadingDetail = false,
    this.isUpdating = false,
    this.isProcessingReport = false,
    this.isLoadingLogs = false,
    this.activeWorkspaceSlug,
    this.activeEntityId,
    this.originFilter = 'my_assigned',
    this.statusFilter,
    this.priorityFilter,
    this.searchQuery = '',
    this.ordering = '-created_at',
    this.errorTitle,
    this.errorMessage,
    this.successMessage,
  });

  TaskState copyWith({
    List<TaskModel>? tasks,
    GlobalActiveTimerResponse? globalActiveTimer,
    Object? selectedTask = _sentinel,
    List<AiReportLogModel>? aiLogs,
    Object? aiPreviewResult = _sentinel,
    Object? duplicateWarningLogUuid = _sentinel,
    bool? isLoadingList,
    bool? isLoadingDetail,
    bool? isUpdating,
    bool? isProcessingReport,
    bool? isLoadingLogs,
    String? activeWorkspaceSlug,
    int? activeEntityId,
    String? originFilter,
    Object? statusFilter = _sentinel,
    Object? priorityFilter = _sentinel,
    String? searchQuery,
    String? ordering,
    Object? errorTitle = _sentinel,
    Object? errorMessage = _sentinel,
    Object? successMessage = _sentinel,
  }) {
    return TaskState(
      tasks: tasks ?? this.tasks,
      globalActiveTimer: globalActiveTimer ?? this.globalActiveTimer,
      selectedTask: identical(selectedTask, _sentinel)
          ? this.selectedTask
          : selectedTask as TaskModel?,
      aiLogs: aiLogs ?? this.aiLogs,
      aiPreviewResult: identical(aiPreviewResult, _sentinel)
          ? this.aiPreviewResult
          : aiPreviewResult as AiReportResult?,
      duplicateWarningLogUuid: identical(duplicateWarningLogUuid, _sentinel)
          ? this.duplicateWarningLogUuid
          : duplicateWarningLogUuid as String?,
      isLoadingList: isLoadingList ?? this.isLoadingList,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      isUpdating: isUpdating ?? this.isUpdating,
      isProcessingReport: isProcessingReport ?? this.isProcessingReport,
      isLoadingLogs: isLoadingLogs ?? this.isLoadingLogs,
      activeWorkspaceSlug: activeWorkspaceSlug ?? this.activeWorkspaceSlug,
      activeEntityId: activeEntityId ?? this.activeEntityId,
      originFilter: originFilter ?? this.originFilter,
      statusFilter: identical(statusFilter, _sentinel)
          ? this.statusFilter
          : statusFilter as String?,
      priorityFilter: identical(priorityFilter, _sentinel)
          ? this.priorityFilter
          : priorityFilter as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      ordering: ordering ?? this.ordering,
      errorTitle: identical(errorTitle, _sentinel)
          ? this.errorTitle
          : errorTitle as String?,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      successMessage: identical(successMessage, _sentinel)
          ? this.successMessage
          : successMessage as String?,
    );
  }

  @override
  List<Object?> get props => [
        tasks,
        globalActiveTimer,
        selectedTask,
        aiLogs,
        aiPreviewResult,
        duplicateWarningLogUuid,
        isLoadingList,
        isLoadingDetail,
        isUpdating,
        isProcessingReport,
        isLoadingLogs,
        activeWorkspaceSlug,
        activeEntityId,
        originFilter,
        statusFilter,
        priorityFilter,
        searchQuery,
        ordering,
        errorTitle,
        errorMessage,
        successMessage,
      ];
}
