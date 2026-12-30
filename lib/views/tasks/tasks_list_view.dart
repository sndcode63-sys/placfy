import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../blocs/task/task_bloc.dart';
import '../../blocs/task/task_event.dart';
import '../../blocs/task/task_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/error_snack.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/motion.dart';
import '../../models/task_model.dart';
import 'task_tracking_screen.dart';
import 'widgets/task_badges.dart';

class TasksListView extends StatefulWidget {
  const TasksListView({super.key});

  @override
  State<TasksListView> createState() => _TasksListViewState();
}

class _TasksListViewState extends State<TasksListView> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  Timer? _ticker;
  DateTime _now = DateTime.now();

  static const _statusChips = [
    ('__all__', 'All'),
    ('pending', 'Pending'),
    ('in_progress', 'In Progress'),
    ('completed', 'Completed'),
    ('cancelled', 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ticker?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _loadTasks({bool silent = false}) {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      context.read<TaskBloc>().add(LoadTasksEvent(
            workspaceSlug: authState.activeWorkspace.slug,
            entityId: authState.activeEntity?.id,
            silent: silent,
          ));
    } else {
      context.read<TaskBloc>().add(LoadTasksEvent(silent: silent));
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      context.read<TaskBloc>().add(LoadTasksEvent(search: value));
    });
  }

  void _openTask(TaskModel task) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskTrackingScreen(
          taskId: task.id.toString(),
          initialTask: task,
        ),
      ),
    ).then((_) {
      if (mounted) _loadTasks(silent: true);
    });
  }

  void _openFilterSheet(TaskState state) {
    String origin = state.originFilter;
    String priority = state.priorityFilter ?? '__all__';
    String ordering = state.ordering;

    showGlassSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return GlassSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filter & Sort Tasks',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Scope',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterOption(
                      'My Assigned',
                      origin == 'my_assigned',
                      () => setSheetState(() => origin = 'my_assigned'),
                    ),
                    _filterOption(
                      'All Tasks',
                      origin == 'all',
                      () => setSheetState(() => origin = 'all'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Priority',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in const [
                      ('__all__', 'All'),
                      ('urgent', 'Urgent'),
                      ('high', 'High'),
                      ('medium', 'Medium'),
                      ('low', 'Low'),
                    ])
                      _filterOption(
                        item.$2,
                        priority == item.$1,
                        () => setSheetState(() => priority = item.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Sort By',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in const [
                      ('-created_at', 'Newest'),
                      ('due_date', 'Due Soon'),
                      ('-due_date', 'Due Latest'),
                      ('priority', 'Priority'),
                    ])
                      _filterOption(
                        item.$2,
                        ordering == item.$1,
                        () => setSheetState(() => ordering = item.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        text: 'Reset',
                        isOutlined: true,
                        height: 48,
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.read<TaskBloc>().add(const LoadTasksEvent(
                                origin: 'my_assigned',
                                status: '__all__',
                                priority: '__all__',
                                ordering: '-created_at',
                              ));
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomButton(
                        text: 'Apply',
                        height: 48,
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.read<TaskBloc>().add(LoadTasksEvent(
                                origin: origin,
                                priority: priority,
                                ordering: ordering,
                              ));
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filterOption(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.tint(AppColors.primary, 0.14),
      backgroundColor: AppColors.surfaceField,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.primaryDeep : AppColors.textSecondary,
      ),
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.borderLight,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TaskBloc, TaskState>(
      builder: (context, state) {
        final activeTimer = state.globalActiveTimer;
        final activeTask = activeTimer.task;

        return RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surfaceSheet,
          onRefresh: () async => _loadTasks(silent: false),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              FloatingNavBar.reserve(context),
            ),
            children: [
              // Active Running Timer Banner
              if (activeTimer.hasActiveTimer &&
                  activeTimer.activeTimer != null &&
                  activeTask != null) ...[
                _ActiveTimerBanner(
                  task: activeTask,
                  timer: activeTimer.activeTimer!,
                  now: _now,
                  onTap: () => _openTask(activeTask),
                ),
                const SizedBox(height: 12),
              ],

              // Search & Filter Row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search assigned tasks...',
                        hintStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: AppColors.textMuted, size: 20),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 18, color: AppColors.textMuted),
                                onPressed: () {
                                  _searchController.clear();
                                  context
                                      .read<TaskBloc>()
                                      .add(const LoadTasksEvent(search: ''));
                                  setState(() {});
                                },
                              ),
                        filled: true,
                        fillColor: AppColors.surfaceField,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: AppColors.borderLight),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: AppColors.borderLight),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                              color: AppColors.primary, width: 1.4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openFilterSheet(state),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: (state.priorityFilter != null ||
                                state.originFilter != 'my_assigned')
                            ? AppColors.tint(AppColors.primary, 0.14)
                            : AppColors.surfaceField,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (state.priorityFilter != null ||
                                  state.originFilter != 'my_assigned')
                              ? AppColors.primary
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        color: (state.priorityFilter != null ||
                                state.originFilter != 'my_assigned')
                            ? AppColors.primaryDeep
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Status filter chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _statusChips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final (value, label) = _statusChips[idx];
                    final selected = (state.statusFilter ?? '__all__') == value;
                    return ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) {
                        context
                            .read<TaskBloc>()
                            .add(LoadTasksEvent(status: value));
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceField,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color:
                            selected ? Colors.white : AppColors.textSecondary,
                      ),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : AppColors.borderLight,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Summary header
              Row(
                children: [
                  Text(
                    state.originFilter == 'my_assigned'
                        ? 'Assigned to you'
                        : 'All workspace tasks',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${state.tasks.length} ${state.tasks.length == 1 ? 'task' : 'tasks'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Error banner
              if (state.errorMessage != null) ...[
                ErrorBanner(
                  title: state.errorTitle,
                  message: state.errorMessage!,
                ),
                const SizedBox(height: 12),
              ],

              // Loading / Empty / List
              if (state.isLoadingList && state.tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (state.tasks.isEmpty)
                const EmptyState(
                  icon: Icons.task_alt_rounded,
                  title: 'No tasks found',
                  message:
                      'Tasks assigned to you will appear here. Pull down to refresh or adjust your filters.',
                )
              else
                for (var i = 0; i < state.tasks.length; i++)
                  FadeSlideIn(
                    key: ValueKey('task_anim_${state.tasks[i].id}'),
                    delay: Duration(milliseconds: (i.clamp(0, 6)) * 45),
                    offsetY: 12,
                    child: _TaskListCard(
                      task: state.tasks[i],
                      isGlobalActive: activeTimer.hasActiveTimer &&
                          activeTask?.id == state.tasks[i].id,
                      onTap: () => _openTask(state.tasks[i]),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _ActiveTimerBanner extends StatelessWidget {
  final TaskModel task;
  final TaskActiveTimer timer;
  final DateTime now;
  final VoidCallback onTap;

  const _ActiveTimerBanner({
    required this.task,
    required this.timer,
    required this.now,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final start = timer.startTime?.toUtc();
    final runningSecs = start == null
        ? 0
        : now.toUtc().difference(start).inSeconds.clamp(0, 864000);
    final totalSecs = task.totalTimeSpent.totalSeconds + runningSecs;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.timer_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active task timer',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                formatTaskElapsed(totalSecs),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDeep,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskListCard extends StatelessWidget {
  final TaskModel task;
  final bool isGlobalActive;
  final VoidCallback onTap;

  const _TaskListCard({
    required this.task,
    required this.isGlobalActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final statusCol = taskStatusColor(task.status);
    final priorityCol = taskPriorityColor(task.priority);

    return GlassCard(
      onTap: onTap,
      hasGlow: isGlobalActive || task.activeTimer != null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TaskPill(label: task.statusDisplay, color: statusCol),
              const SizedBox(width: 6),
              TaskPill(label: task.priorityDisplay, color: priorityCol),
              const Spacer(),
              if (task.isOverdue && task.status != 'completed')
                const TaskPill(
                  label: 'Overdue',
                  color: AppColors.statusError,
                  icon: Icons.warning_amber_rounded,
                )
              else if (task.activeTimer != null || isGlobalActive)
                const TaskPill(
                  label: 'Live',
                  color: AppColors.statusSuccess,
                  icon: Icons.fiber_manual_record_rounded,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            task.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.25,
            ),
          ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              task.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TaskProgressBar(progress: task.currentProgress)),
              const SizedBox(width: 10),
              Text(
                '${task.currentProgress}%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _metaItem(
                Icons.checklist_rounded,
                '${task.checklistSummary.completed}/${task.checklistSummary.total}',
              ),
              _metaItem(Icons.schedule_rounded, task.totalTimeSpent.display),
              if (task.dueDate != null)
                _metaItem(
                  Icons.event_rounded,
                  formatTaskDate(task.dueDate),
                  color: task.isOverdue && task.status != 'completed'
                      ? AppColors.statusError
                      : null,
                ),
              if (task.commentsCount > 0)
                _metaItem(Icons.chat_bubble_outline_rounded,
                    '${task.commentsCount}'),
              if (task.attachmentsCount > 0)
                _metaItem(
                    Icons.attach_file_rounded, '${task.attachmentsCount}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metaItem(IconData icon, String text, {Color? color}) {
    final c = color ?? AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: c,
          ),
        ),
      ],
    );
  }
}
