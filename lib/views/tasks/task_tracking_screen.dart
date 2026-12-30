import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/task/task_bloc.dart';
import '../../blocs/task/task_event.dart';
import '../../blocs/task/task_state.dart';
import '../../core/service/file_download_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/error_snack.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../models/task_model.dart';
import 'report_upload_screen.dart';
import 'widgets/task_badges.dart';

class TaskTrackingScreen extends StatefulWidget {
  final String taskId;
  final TaskModel? initialTask;

  const TaskTrackingScreen({
    super.key,
    required this.taskId,
    this.initialTask,
  });

  @override
  State<TaskTrackingScreen> createState() => _TaskTrackingScreenState();
}

class _TaskTrackingScreenState extends State<TaskTrackingScreen> {
  static String _cleanExecutionNote(String raw) {
    return raw
        .replaceFirst(RegExp(r'^\s*\[[^\]]*•[^\]]*\]\s*'), '')
        .replaceFirst(
          RegExp(r'^\s*\[[^\]]*\.(pdf|docx|eml|txt)\]\s*',
              caseSensitive: false),
          '',
        )
        .trim();
  }

  Timer? _pollTimer;
  Timer? _ticker;
  DateTime _now = DateTime.now();
  int _selectedSection = 0; // 0=Checklist, 1=Time, 2=Files, 3=Comments, 4=Messages
  bool _markedReadOnce = false;
  final Set<String> _downloadingKeys = {};
  final FileDownloadService _downloadService = FileDownloadService();

  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<TaskBloc>().add(LoadTaskDetailEvent(taskId: widget.taskId));
    // Auto-poll every 15s for live updates from other users (per API guide)
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        context
            .read<TaskBloc>()
            .add(LoadTaskDetailEvent(taskId: widget.taskId, silent: true));
      }
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _ticker?.cancel();
    _commentController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  TaskModel? _resolveTask(TaskState state) {
    if (state.selectedTask != null &&
        state.selectedTask!.id.toString() == widget.taskId) {
      return state.selectedTask;
    }
    return widget.initialTask;
  }

  void _openReportUpload(TaskModel task) {
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (_) => ReportUploadScreen(taskId: widget.taskId, task: task),
      ),
    )
        .then((_) {
      if (mounted) {
        context
            .read<TaskBloc>()
            .add(LoadTaskDetailEvent(taskId: widget.taskId, silent: true));
      }
    });
  }

  void _openProgressSheet(TaskModel task) {
    double pct = task.currentProgress.toDouble();
    final noteCtrl = TextEditingController();
    showGlassSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => GlassSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Update Progress',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '0% sets Pending, 1–99% sets In Progress, and 100% marks Completed automatically.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text('Progress',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(
                    '${pct.round()}%',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: pct,
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: AppColors.primary,
                onChanged: (v) => setSheetState(() => pct = v),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Progress note',
                hint: 'What did you complete?',
                controller: noteCtrl,
                maxLines: 3,
              ),
              const SizedBox(height: 18),
              CustomButton(
                text: 'Save Progress',
                onPressed: () {
                  Navigator.pop(ctx);
                  context.read<TaskBloc>().add(AddTaskProgressEvent(
                        taskId: widget.taskId,
                        percentage: pct.round(),
                        note: noteCtrl.text,
                      ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddChecklistSheet() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showGlassSheet<void>(
      context,
      (ctx) => GlassSheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add Checklist Step',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Step title',
              hint: 'e.g. Submit signed form',
              controller: titleCtrl,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Description (optional)',
              hint: 'Optional step details',
              controller: descCtrl,
              maxLines: 2,
            ),
            const SizedBox(height: 18),
            CustomButton(
              text: 'Add Step',
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                context.read<TaskBloc>().add(AddChecklistItemEvent(
                      taskId: widget.taskId,
                      title: titleCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                    ));
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openEditChecklistItemSheet(ChecklistItemModel item) {
    final notesCtrl = TextEditingController(text: item.executionNotes);
    final proofCtrl = TextEditingController(text: item.proofUrl);
    showGlassSheet<void>(
      context,
      (ctx) => GlassSheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Execution notes',
              hint: 'Add notes about completing this step',
              controller: notesCtrl,
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Proof URL',
              hint: 'https://...',
              controller: proofCtrl,
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 18),
            CustomButton(
              text: 'Save Notes & Proof',
              onPressed: () {
                Navigator.pop(ctx);
                context.read<TaskBloc>().add(UpdateChecklistItemEvent(
                      taskId: widget.taskId,
                      itemId: item.id,
                      executionNotes: notesCtrl.text.trim(),
                      proofUrl: proofCtrl.text.trim(),
                    ));
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openManualTimeSheet() {
    DateTime start = DateTime.now().subtract(const Duration(hours: 1));
    DateTime end = DateTime.now();
    final descCtrl = TextEditingController();

    showGlassSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => GlassSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Log Manual Time',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconBadge(
                    icon: Icons.play_circle_outline_rounded, size: 40),
                title: const Text('Start time',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                subtitle: Text(
                  formatTaskDate(start, withTime: true),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                ),
                trailing: const Icon(Icons.edit_calendar_rounded, size: 18),
                onTap: () async {
                  final picked = await _pickDateTime(ctx, start);
                  if (picked != null) setSheetState(() => start = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconBadge(
                  icon: Icons.stop_circle_outlined,
                  color: AppColors.accent,
                  size: 40,
                ),
                title: const Text('End time',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                subtitle: Text(
                  formatTaskDate(end, withTime: true),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                ),
                trailing: const Icon(Icons.edit_calendar_rounded, size: 18),
                onTap: () async {
                  final picked = await _pickDateTime(ctx, end);
                  if (picked != null) setSheetState(() => end = picked);
                },
              ),
              const SizedBox(height: 8),
              AppTextField(
                label: 'Description',
                hint: 'e.g. Offline audit session',
                controller: descCtrl,
              ),
              const SizedBox(height: 18),
              CustomButton(
                text: 'Log Time',
                onPressed: () {
                  if (!end.isAfter(start)) {
                    showErrorSnack(ctx, 'Invalid time',
                        'End time must be after start time.');
                    return;
                  }
                  Navigator.pop(ctx);
                  context.read<TaskBloc>().add(LogManualTaskTimeEvent(
                        taskId: widget.taskId,
                        startTime: start,
                        endTime: end,
                        description: descCtrl.text,
                      ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext ctx, DateTime initial) async {
    final date = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !ctx.mounted) return null;
    final time = await showTimePicker(
      context: ctx,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickAndUploadAttachment() async {
    final res = await FilePicker.pickFiles(withData: false);
    if (res == null || res.files.isEmpty) return;
    final file = res.files.first;
    if (file.path == null) return;
    if (!mounted) return;
    context.read<TaskBloc>().add(UploadTaskAttachmentEvent(
          taskId: widget.taskId,
          filePath: file.path!,
          fileName: file.name,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        title: const Text(
          'Task Tracking',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context
                .read<TaskBloc>()
                .add(LoadTaskDetailEvent(taskId: widget.taskId)),
          ),
        ],
      ),
      body: AppBackground(
        child: BlocConsumer<TaskBloc, TaskState>(
          listener: (context, state) {
            if (state.successMessage != null) {
              showSuccessSnack(context, state.successMessage!);
              context.read<TaskBloc>().add(const ClearTaskFeedbackEvent());
            } else if (state.errorMessage != null) {
              showErrorSnack(context, state.errorTitle, state.errorMessage!);
              context.read<TaskBloc>().add(const ClearTaskFeedbackEvent());
            }
          },
          builder: (context, state) {
            final task = _resolveTask(state);
            if (task == null) {
              if (state.isLoadingDetail) {
                return const Center(child: CircularProgressIndicator());
              }
              return const EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Task unavailable',
                message: 'Could not load this task. Please go back and retry.',
              );
            }

            final runningSecs = task.activeTimer?.startTime == null
                ? 0
                : _now
                    .toUtc()
                    .difference(task.activeTimer!.startTime!.toUtc())
                    .inSeconds
                    .clamp(0, 864000);
            final liveTotalSecs =
                task.totalTimeSpent.totalSeconds + runningSecs;

            return RefreshIndicator(
              color: AppColors.accent,
              onRefresh: () async {
                context
                    .read<TaskBloc>()
                    .add(LoadTaskDetailEvent(taskId: widget.taskId));
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  // 1. Overview Header Card
                  _buildOverviewCard(task, state.isUpdating),
                  const SizedBox(height: 12),

                  // 2. Live Timer Card
                  _buildTimerCard(task, liveTotalSecs, state.isUpdating),
                  const SizedBox(height: 12),

                  // 3. AI Report Upload CTA
                  if (task.isCurrentUserAssignee) ...[
                    GlassCard(
                      margin: EdgeInsets.zero,
                      borderColor: AppColors.tint(AppColors.violet, 0.35),
                      onTap: () => _openReportUpload(task),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const IconBadge(
                            icon: Icons.auto_awesome_rounded,
                            color: AppColors.violet,
                            size: 42,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AI Report-to-Checklist',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Upload .pdf, .docx, .eml, .txt or paste report text',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: AppColors.violet),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 4. Section Switcher Tabs
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _sectionTab(0, 'Checklist', task.checklistItems.length),
                        const SizedBox(width: 8),
                        _sectionTab(1, 'Time', task.timeEntries.length),
                        const SizedBox(width: 8),
                        _sectionTab(2, 'Files', task.attachments.length),
                        const SizedBox(width: 8),
                        _sectionTab(3, 'Comments', task.comments.length),
                        const SizedBox(width: 8),
                        _sectionTab(
                          4,
                          'Messages',
                          task.unreadMessagesCount > 0
                              ? task.unreadMessagesCount
                              : task.conversations.length,
                          highlightBadge: task.unreadMessagesCount > 0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 5. Active Section Body
                  if (_selectedSection == 0) _buildChecklistSection(task),
                  if (_selectedSection == 1) _buildTimeAndProgressSection(task),
                  if (_selectedSection == 2) _buildAttachmentsSection(task),
                  if (_selectedSection == 3) _buildCommentsSection(task),
                  if (_selectedSection == 4) _buildMessagesSection(task),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sectionTab(int idx, String label, int count,
      {bool highlightBadge = false}) {
    final selected = _selectedSection == idx;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedSection = idx);
        if (idx == 4 && !_markedReadOnce) {
          _markedReadOnce = true;
          context
              .read<TaskBloc>()
              .add(MarkTaskMessagesReadEvent(taskId: widget.taskId));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceField,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderLight,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: highlightBadge
                      ? AppColors.statusError
                      : selected
                          ? Colors.white.withValues(alpha: 0.25)
                          : AppColors.borderLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: (highlightBadge || selected)
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewCard(TaskModel task, bool isUpdating) {
    return GlassCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TaskPill(
                  label: task.statusDisplay, color: taskStatusColor(task.status)),
              TaskPill(
                  label: task.priorityDisplay,
                  color: taskPriorityColor(task.priority)),
              TaskPill(label: task.categoryDisplay, color: AppColors.accent),
              if (task.isOverdue && task.status != 'completed')
                const TaskPill(
                  label: 'Overdue',
                  color: AppColors.statusError,
                  icon: Icons.warning_amber_rounded,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            task.title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.25,
            ),
          ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              task.description,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  Icons.person_outline_rounded,
                  'Assignee',
                  task.assignedToName.isEmpty ? 'Unassigned' : task.assignedToName,
                ),
              ),
              Expanded(
                child: _infoTile(
                  Icons.supervisor_account_outlined,
                  'Created by',
                  task.createdByName.isEmpty ? '—' : task.createdByName,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  Icons.event_rounded,
                  'Due date',
                  formatTaskDate(task.dueDate),
                ),
              ),
              Expanded(
                child: _infoTile(
                  Icons.speed_rounded,
                  'Est. / Velocity',
                  '${task.estimatedHours ?? '—'}h • ${task.progressVelocity.toStringAsFixed(1)}%/d',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text(
                'Progress',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary),
              ),
              const Spacer(),
              Text(
                '${task.currentProgress}%',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary),
              ),
              if (task.isCurrentUserAssignee) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _openProgressSheet(task),
                  child: const Text(
                    'Update',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDeep,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          TaskProgressBar(progress: task.currentProgress, height: 9),
          if (task.isCurrentUserAssignee) ...[
            const SizedBox(height: 14),
            const Text(
              'Update status',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final item in const [
                  ('pending', 'Pending'),
                  ('in_progress', 'In Progress'),
                  ('completed', 'Completed'),
                ]) ...[
                  if (item.$1 != 'pending') const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: isUpdating || task.status == item.$1
                          ? null
                          : () => context.read<TaskBloc>().add(
                                UpdateTaskStatusEvent(
                                  taskId: widget.taskId,
                                  status: item.$1,
                                ),
                              ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: task.status == item.$1
                              ? taskStatusColor(item.$1)
                              : AppColors.surfaceField,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: task.status == item.$1
                                ? taskStatusColor(item.$1)
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: task.status == item.$1
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style:
                    const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimerCard(TaskModel task, int liveTotalSecs, bool isUpdating) {
    final isRunning = task.activeTimer != null;
    return GlassCard(
      margin: EdgeInsets.zero,
      hasGlow: isRunning,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(
            icon: isRunning ? Icons.timer_rounded : Icons.schedule_rounded,
            color: isRunning ? AppColors.statusSuccess : AppColors.primary,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRunning ? 'Live stopwatch running' : 'Total time spent',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatTaskElapsed(liveTotalSecs),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (task.isCurrentUserAssignee) ...[
            if (isRunning)
              ElevatedButton.icon(
                onPressed: isUpdating
                    ? null
                    : () => context.read<TaskBloc>().add(StopTaskTimerEvent(
                          taskId: widget.taskId,
                          timeEntryId: task.activeTimer!.id,
                        )),
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: const Text('Stop'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.statusError,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: isUpdating
                    ? null
                    : () => context.read<TaskBloc>().add(StartTaskTimerEvent(
                          taskId: widget.taskId,
                          description: 'Working on ${task.title}',
                        )),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Start'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.statusSuccess,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildChecklistSection(TaskModel task) {
    final canAdd = task.isCurrentUserAssignee || task.isCurrentUserCreator;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Checklist (${task.checklistSummary.completed}/${task.checklistSummary.total})',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            if (canAdd)
              TextButton.icon(
                onPressed: _openAddChecklistSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add step'),
              ),
          ],
        ),
        if (task.checklistItems.isEmpty)
          const EmptyState(
            icon: Icons.checklist_rounded,
            title: 'No checklist steps yet',
            message: 'Add steps manually or upload a work report with AI.',
          )
        else
          ...task.checklistItems.map((item) => GlassCard(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: item.completed,
                          activeColor: AppColors.statusSuccess,
                          onChanged: task.isCurrentUserAssignee
                              ? (v) => context
                                  .read<TaskBloc>()
                                  .add(ToggleChecklistItemEvent(
                                    taskId: widget.taskId,
                                    itemId: item.id,
                                    completed: v ?? false,
                                  ))
                              : null,
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: item.completed
                                        ? AppColors.textMuted
                                        : AppColors.textPrimary,
                                    decoration: item.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                if (item.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    item.description,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                if (_cleanExecutionNote(item.executionNotes)
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Notes: ${_cleanExecutionNote(item.executionNotes)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryDeep,
                                    ),
                                  ),
                                ],
                                if (item.proofUrl.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.link_rounded,
                                          size: 14, color: AppColors.accent),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          item.proofUrl,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.accent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (task.isCurrentUserAssignee)
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded,
                                size: 18, color: AppColors.textMuted),
                            onSelected: (v) {
                              if (v == 'edit') {
                                _openEditChecklistItemSheet(item);
                              } else if (v == 'remove') {
                                context
                                    .read<TaskBloc>()
                                    .add(RemoveChecklistItemEvent(
                                      taskId: widget.taskId,
                                      itemId: item.id,
                                    ));
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit notes & proof'),
                              ),
                              PopupMenuItem(
                                value: 'remove',
                                child: Text('Remove step'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              )),
      ],
    );
  }

  Widget _buildTimeAndProgressSection(TaskModel task) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Time Entries',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            if (task.isCurrentUserAssignee)
              TextButton.icon(
                onPressed: _openManualTimeSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Log manual'),
              ),
          ],
        ),
        if (task.timeEntries.isEmpty)
          const EmptyState(
            icon: Icons.schedule_rounded,
            title: 'No time entries yet',
            message: 'Start the live timer or log time manually.',
          )
        else
          ...task.timeEntries.map((entry) => GlassCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    IconBadge(
                      icon: entry.isManual
                          ? Icons.edit_calendar_rounded
                          : Icons.timer_rounded,
                      color: entry.isManual
                          ? AppColors.violet
                          : AppColors.statusSuccess,
                      size: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.description.isEmpty
                                ? 'Work session'
                                : entry.description,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${entry.userName} • ${formatTaskDate(entry.startTime, withTime: true)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      entry.durationDisplay.isNotEmpty
                          ? entry.durationDisplay
                          : formatTaskElapsed(entry.durationSeconds),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                  ],
                ),
              )),
        const SectionTitle('Progress History'),
        if (task.progressUpdates.isEmpty)
          const Text(
            'No progress updates logged yet.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          )
        else
          ...task.progressUpdates.map((p) => GlassCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TaskPill(
                      label: '${p.percentage}%',
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (p.note.isNotEmpty)
                            Text(
                              p.note,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          Text(
                            '${p.updatedByName} • ${formatTaskDate(p.updatedAt, withTime: true)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
      ],
    );
  }

  Widget _buildAttachmentsSection(TaskModel task) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Attachments',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _pickAndUploadAttachment,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Upload file'),
            ),
          ],
        ),
        if (task.attachments.isEmpty)
          const EmptyState(
            icon: Icons.attach_file_rounded,
            title: 'No attachments yet',
            message: 'Upload documents, images, or reports for this task.',
          )
        else
          ...task.attachments.map((file) {
            final dlKey = '${file.id}_${file.filename}';
            final isDownloading = _downloadingKeys.contains(dlKey);
            final canDownload = file.fileUrl.trim().isNotEmpty;
            return GlassCard(
              padding: const EdgeInsets.all(12),
              onTap: canDownload && !isDownloading
                  ? () => _downloadAttachment(file)
                  : null,
              child: Row(
                children: [
                  const IconBadge(
                    icon: Icons.insert_drive_file_rounded,
                    color: AppColors.primary,
                    size: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file.filename,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          [
                            file.fileSizeDisplay,
                            file.uploadedByName,
                            if (file.uploadedAt != null)
                              formatTaskDate(file.uploadedAt, withTime: true),
                          ].where((s) => s.isNotEmpty).join(' • '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isDownloading)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.primary,
                      ),
                    )
                  else
                    IconButton(
                      tooltip: canDownload ? 'Download file' : 'URL unavailable',
                      onPressed: canDownload
                          ? () => _downloadAttachment(file)
                          : null,
                      icon: Icon(
                        Icons.download_rounded,
                        color: canDownload
                            ? AppColors.primary
                            : AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Future<void> _downloadAttachment(TaskAttachmentModel file) async {
    final dlKey = '${file.id}_${file.filename}';
    if (_downloadingKeys.contains(dlKey)) return;
    setState(() => _downloadingKeys.add(dlKey));
    try {
      final result = await _downloadService.downloadFile(
        rawUrl: file.fileUrl,
        fileName: file.filename,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.statusSuccessBg,
            duration: const Duration(seconds: 5),
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.statusSuccess,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Saved to ${result.displayPath}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            action: result.uri == null
                ? null
                : SnackBarAction(
                    label: 'Open',
                    textColor: AppColors.primaryDeep,
                    onPressed: () async {
                      final ok = await FileDownloadService.openFile(
                        uri: result.uri!,
                        mimeType: result.mimeType,
                      );
                      if (!ok && mounted) {
                        showErrorSnack(
                          context,
                          'Cannot open file',
                          'No app found to open this file. Check your Downloads folder.',
                        );
                      }
                    },
                  ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      showErrorSnack(
        context,
        'Download failed',
        e.toString().replaceFirst('Bad state: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingKeys.remove(dlKey));
      }
    }
  }

  Widget _buildCommentsSection(TaskModel task) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (task.comments.isEmpty)
          const EmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No comments yet',
            message: 'Share an update with everyone watching this task.',
          )
        else
          ...task.comments.map((c) => GlassCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          c.authorName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          formatTaskDate(c.createdAt, withTime: true),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.content,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                decoration: InputDecoration(
                  hintText: 'Write a comment...',
                  filled: true,
                  fillColor: AppColors.surfaceField,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: AppColors.primary),
              icon: const Icon(Icons.send_rounded, color: Colors.white),
              onPressed: () {
                final text = _commentController.text.trim();
                if (text.isEmpty) return;
                _commentController.clear();
                context.read<TaskBloc>().add(AddTaskCommentEvent(
                      taskId: widget.taskId,
                      content: text,
                    ));
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessagesSection(TaskModel task) {
    final partner = task.directMessagePartner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (partner != null) ...[
          GlassCard(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const IconBadge(
                    icon: Icons.mark_chat_unread_rounded,
                    color: AppColors.accent,
                    size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        partner.fullName,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [partner.roleBadge, partner.email]
                            .where((s) => s.isNotEmpty)
                            .join(' • '),
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (task.conversations.isEmpty)
          const EmptyState(
            icon: Icons.forum_outlined,
            title: 'No direct messages yet',
            message: 'Send a private 1:1 message about this task.',
          )
        else
          ...task.conversations.map((m) {
            final fromPartner = partner != null && m.sender == partner.id;
            return Align(
              alignment:
                  fromPartner ? Alignment.centerLeft : Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: fromPartner ? Colors.white : AppColors.primary,
                  borderRadius: BorderRadius.circular(16),
                  border: fromPartner
                      ? Border.all(color: AppColors.borderLight)
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.senderName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: fromPartner
                            ? AppColors.textMuted
                            : Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      m.message,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: fromPartner
                            ? AppColors.textPrimary
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatTaskDate(m.sentAt, withTime: true),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: fromPartner
                            ? AppColors.textMuted
                            : Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        if (partner != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  decoration: InputDecoration(
                    hintText: 'Message ${partner.fullName}...',
                    filled: true,
                    fillColor: AppColors.surfaceField,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: AppColors.accent),
                icon: const Icon(Icons.send_rounded, color: Colors.white),
                onPressed: () {
                  final text = _messageController.text.trim();
                  if (text.isEmpty) return;
                  _messageController.clear();
                  context.read<TaskBloc>().add(SendTaskMessageEvent(
                        taskId: widget.taskId,
                        receiverId: partner.id,
                        message: text,
                      ));
                },
              ),
            ],
          ),
        ],
      ],
    );
  }
}
