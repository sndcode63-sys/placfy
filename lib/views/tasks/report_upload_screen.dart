import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/task/task_bloc.dart';
import '../../blocs/task/task_event.dart';
import '../../blocs/task/task_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/error_snack.dart';
import '../../core/widgets/glass_card.dart';
import '../../models/task_model.dart';
import 'widgets/task_badges.dart';

class ReportUploadScreen extends StatefulWidget {
  final String taskId;
  final TaskModel task;

  const ReportUploadScreen({
    super.key,
    required this.taskId,
    required this.task,
  });

  @override
  State<ReportUploadScreen> createState() => _ReportUploadScreenState();
}

class _ReportUploadScreenState extends State<ReportUploadScreen> {
  static const int _maxBytes = 10 * 1024 * 1024; // 10 MB

  int _inputMode = 0; // 0=file, 1=text/email, 2=existing attachment
  bool _saveAsAttachment = true;
  bool _autoSyncProgress = true;

  // Option A: file upload
  String? _selectedFilePath;
  String? _selectedFileName;
  int? _selectedFileSize;
  final TextEditingController _fileNotesController = TextEditingController();

  // Option B: text / email body
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _reportTextController = TextEditingController();

  // Option C: existing attachment
  int? _selectedAttachmentId;
  bool _awaitingFinalize = false;

  // Preview selection state
  String? _activePreviewLogUuid;
  final Set<String> _selectedUpdateIds = <String>{};
  final Set<int> _selectedNewIndices = <int>{};
  final Map<String, TextEditingController> _updateNoteControllers = {};
  final Map<int, TextEditingController> _newItemTitleControllers = {};

  @override
  void initState() {
    super.initState();
    context.read<TaskBloc>().add(const ClearAiPreviewEvent());
    context.read<TaskBloc>().add(LoadAiReportLogsEvent(taskId: widget.taskId));
  }

  @override
  void dispose() {
    _fileNotesController.dispose();
    _subjectController.dispose();
    _reportTextController.dispose();
    for (final c in _updateNoteControllers.values) {
      c.dispose();
    }
    for (final c in _newItemTitleControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncPreviewSelection(AiReportResult? preview) {
    final log = preview?.log;
    if (log == null) {
      _activePreviewLogUuid = null;
      return;
    }
    if (_activePreviewLogUuid == log.uuid) return;
    _activePreviewLogUuid = log.uuid;
    _selectedUpdateIds.clear();
    _selectedNewIndices.clear();
    for (final c in _updateNoteControllers.values) {
      c.dispose();
    }
    for (final c in _newItemTitleControllers.values) {
      c.dispose();
    }
    _updateNoteControllers.clear();
    _newItemTitleControllers.clear();

    for (final u in log.matchedUpdates) {
      final id = (u['item_id'] ?? u['id'] ?? '').toString();
      if (id.isNotEmpty) {
        _selectedUpdateIds.add(id);
        final note = (u['execution_notes'] ?? u['note'] ?? u['reason'] ?? '')
            .toString();
        _updateNoteControllers[id] = TextEditingController(text: note);
      }
    }
    for (var i = 0; i < log.newItems.length; i++) {
      _selectedNewIndices.add(i);
      final title = (log.newItems[i]['title'] ?? '').toString();
      _newItemTitleControllers[i] = TextEditingController(text: title);
    }
  }

  Future<void> _pickReportFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'eml', 'txt'],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final path = file.path;
    if (path == null) {
      if (mounted) {
        showErrorSnack(
            context, 'File error', 'Could not read the selected file path.');
      }
      return;
    }
    final size = file.size > 0 ? file.size : await File(path).length();
    if (size > _maxBytes) {
      if (mounted) {
        showErrorSnack(
          context,
          'File too large',
          'Please pick a .pdf, .docx, .eml, or .txt file under 10 MB.',
        );
      }
      return;
    }
    setState(() {
      _selectedFilePath = path;
      _selectedFileName = file.name;
      _selectedFileSize = size;
    });
  }

  void _submitReport(String mode) {
    final bloc = context.read<TaskBloc>();
    if (_inputMode == 0) {
      if (_selectedFilePath == null || _selectedFileName == null) {
        showErrorSnack(
          context,
          'No file selected',
          'Choose a .pdf, .docx, .eml, or .txt report file first.',
        );
        return;
      }
      _awaitingFinalize = mode == 'apply';
      bloc.add(ProcessAiReportFileEvent(
        taskId: widget.taskId,
        filePath: _selectedFilePath!,
        fileName: _selectedFileName!,
        mode: mode,
        saveAsAttachment: _saveAsAttachment,
        autoSyncProgress: _autoSyncProgress,
        reportText: _fileNotesController.text,
      ));
    } else if (_inputMode == 1) {
      if (_reportTextController.text.trim().isEmpty) {
        showErrorSnack(
          context,
          'Empty report',
          'Paste your work report or email body first.',
        );
        return;
      }
      _awaitingFinalize = mode == 'apply';
      bloc.add(ProcessAiReportTextEvent(
        taskId: widget.taskId,
        reportText: _reportTextController.text,
        emailSubject: _subjectController.text,
        mode: mode,
        autoSyncProgress: _autoSyncProgress,
      ));
    } else {
      if (_selectedAttachmentId == null) {
        showErrorSnack(
          context,
          'No attachment selected',
          'Select one of the task attachments to process.',
        );
        return;
      }
      _awaitingFinalize = mode == 'apply';
      bloc.add(ProcessAiReportAttachmentEvent(
        taskId: widget.taskId,
        attachmentId: _selectedAttachmentId!,
        mode: mode,
        autoSyncProgress: _autoSyncProgress,
      ));
    }
  }

  void _confirmPreview(AiReportLogModel log) {
    final editedUpdates = <String, dynamic>{};
    for (final id in _selectedUpdateIds) {
      final ctrl = _updateNoteControllers[id];
      if (ctrl != null && ctrl.text.trim().isNotEmpty) {
        editedUpdates[id] = {'execution_notes': ctrl.text.trim()};
      }
    }
    final editedNewItems = <String, dynamic>{};
    for (final idx in _selectedNewIndices) {
      final ctrl = _newItemTitleControllers[idx];
      if (ctrl != null && ctrl.text.trim().isNotEmpty) {
        editedNewItems['$idx'] = {'title': ctrl.text.trim()};
      }
    }
    _awaitingFinalize = true;
    context.read<TaskBloc>().add(ConfirmAiReportEvent(
          taskId: widget.taskId,
          logUuid: log.uuid,
          selectedUpdateIds: _selectedUpdateIds.toList(),
          selectedNewIndices: _selectedNewIndices.toList(),
          editedUpdates: editedUpdates,
          editedNewItems: editedNewItems,
          autoSyncProgress: _autoSyncProgress,
          attachmentId: _inputMode == 2 ? _selectedAttachmentId : null,
        ));
  }

  void _revertLog(AiReportLogModel log) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revert AI import?'),
        content: const Text(
          'This will restore the task checklist items to how they were before this AI import.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _awaitingFinalize = false;
              context.read<TaskBloc>().add(RevertAiReportEvent(
                    taskId: widget.taskId,
                    logUuid: log.uuid,
                  ));
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.statusError),
            child: const Text('Revert'),
          ),
        ],
      ),
    );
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
          'AI Report Upload',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: AppBackground(
        child: BlocConsumer<TaskBloc, TaskState>(
          listener: (context, state) {
            if (state.successMessage != null) {
              final shouldPop = _awaitingFinalize;
              _awaitingFinalize = false;
              showSuccessSnack(context, state.successMessage!);
              context.read<TaskBloc>().add(const ClearTaskFeedbackEvent());
              if (shouldPop && Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            } else if (state.errorMessage != null) {
              _awaitingFinalize = false;
              showErrorSnack(context, state.errorTitle, state.errorMessage!);
              context.read<TaskBloc>().add(const ClearTaskFeedbackEvent());
            }
          },
          builder: (context, state) {
            final task = state.selectedTask?.id == widget.task.id
                ? state.selectedTask!
                : widget.task;
            final preview = state.aiPreviewResult;
            _syncPreviewSelection(preview);

            final eligibleAttachments =
                task.attachments.where((a) => a.isReportEligible).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                // Task context header
                GlassCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const IconBadge(
                        icon: Icons.auto_awesome_rounded,
                        color: AppColors.violet,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'AI Report-to-Checklist',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.violet,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (!task.isCurrentUserAssignee) ...[
                  const ErrorBanner(
                    title: 'Assignee only',
                    message:
                        'Only the assigned user can process AI reports for this task.',
                  ),
                  const SizedBox(height: 14),
                ],

                if (state.duplicateWarningLogUuid != null) ...[
                  ErrorBanner(
                    title: 'Duplicate report detected',
                    message:
                        'This report was already extracted (log: ${state.duplicateWarningLogUuid}). You can review or revert it in History below.',
                  ),
                  const SizedBox(height: 14),
                ],

                // Input mode selector
                GlassCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Report Source',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _modeTab(0, Icons.upload_file_rounded, 'File'),
                          const SizedBox(width: 8),
                          _modeTab(1, Icons.text_snippet_rounded, 'Text/Email'),
                          const SizedBox(width: 8),
                          _modeTab(2, Icons.attach_file_rounded, 'Attached'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_inputMode == 0) _buildFilePicker(),
                      if (_inputMode == 1) _buildTextInput(),
                      if (_inputMode == 2)
                        _buildExistingAttachments(eligibleAttachments),
                      const SizedBox(height: 14),
                      const Divider(),
                      if (_inputMode == 0)
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Save as task attachment',
                            style: TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                          value: _saveAsAttachment,
                          activeTrackColor: AppColors.primary,
                          onChanged: (v) =>
                              setState(() => _saveAsAttachment = v),
                        ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Auto-sync progress & status',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        value: _autoSyncProgress,
                        activeTrackColor: AppColors.primary,
                        onChanged: (v) => setState(() => _autoSyncProgress = v),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: CustomButton(
                              text: 'Preview with AI',
                              icon: Icons.preview_rounded,
                              isLoading: state.isProcessingReport,
                              height: 48,
                              onPressed: task.isCurrentUserAssignee &&
                                      !state.isProcessingReport
                                  ? () => _submitReport('preview')
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CustomButton(
                              text: 'Direct Apply',
                              icon: Icons.bolt_rounded,
                              isOutlined: true,
                              height: 48,
                              onPressed: task.isCurrentUserAssignee &&
                                      !state.isProcessingReport
                                  ? () => _submitReport('apply')
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Preview Review Section
                if (preview?.log != null) ...[
                  const SectionTitle('Review AI Preview'),
                  _buildPreviewCard(preview!.log!, state.isProcessingReport),
                ],

                // History Logs Section
                const SectionTitle('AI Processing History'),
                if (state.isLoadingLogs && state.aiLogs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.aiLogs.isEmpty)
                  const EmptyState(
                    icon: Icons.history_edu_rounded,
                    title: 'No reports processed yet',
                    message:
                        'Upload a .pdf, .docx, .eml, or .txt work report to automatically update checklist steps.',
                  )
                else
                  ...state.aiLogs.map(_buildLogCard),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _modeTab(int index, IconData icon, String label) {
    final selected = _inputMode == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _inputMode = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.tint(AppColors.primary, 0.14)
                : AppColors.surfaceField,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color:
                    selected ? AppColors.primaryDeep : AppColors.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? AppColors.primaryDeep
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilePicker() {
    final sizeMb = _selectedFileSize != null
        ? '${(_selectedFileSize! / (1024 * 1024)).toStringAsFixed(2)} MB'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _pickReportFile,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surfaceField,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _selectedFileName != null
                    ? AppColors.primary
                    : AppColors.borderSubtle,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  _selectedFileName != null
                      ? Icons.description_rounded
                      : Icons.cloud_upload_outlined,
                  size: 32,
                  color: _selectedFileName != null
                      ? AppColors.primary
                      : AppColors.textMuted,
                ),
                const SizedBox(height: 8),
                Text(
                  _selectedFileName ?? 'Tap to choose report file',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sizeMb != null
                      ? '$sizeMb • Tap to replace'
                      : 'Supports .pdf, .docx, .eml, .txt (up to 10 MB)',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Optional notes',
          hint: 'Add context for the AI extraction...',
          controller: _fileNotesController,
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildTextInput() {
    return Column(
      children: [
        AppTextField(
          label: 'Email subject (optional)',
          hint: 'e.g. Daily Field Inspection Report',
          controller: _subjectController,
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Report text or email body',
          hint: 'Paste your completed work summary here...',
          controller: _reportTextController,
          maxLines: 6,
        ),
      ],
    );
  }

  Widget _buildExistingAttachments(List<TaskAttachmentModel> files) {
    if (files.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceField,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'No eligible attachments (.pdf, .docx, .eml, .txt) found on this task yet.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }

    return Column(
      children: files.map((file) {
        final selected = _selectedAttachmentId == file.id;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.tint(AppColors.primary, 0.1)
                : AppColors.surfaceField,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
            ),
          ),
          child: ListTile(
            dense: true,
            leading: Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.primary : AppColors.textMuted,
            ),
            title: Text(
              file.filename,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              [file.fileSizeDisplay, file.uploadedByName]
                  .where((s) => s.isNotEmpty)
                  .join(' • '),
              style: const TextStyle(fontSize: 11.5),
            ),
            onTap: () => setState(() => _selectedAttachmentId = file.id),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPreviewCard(AiReportLogModel log, bool busy) {
    return GlassCard(
      margin: EdgeInsets.zero,
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (log.detectedIndustry.isNotEmpty) ...[
            TaskPill(
              label: log.detectedIndustry,
              color: AppColors.violet,
              icon: Icons.auto_awesome_rounded,
            ),
            const SizedBox(height: 10),
          ],
          if (log.executiveSummary.isNotEmpty) ...[
            const Text(
              'Executive Summary',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              log.executiveSummary,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (log.matchedUpdates.isNotEmpty) ...[
            Text(
              'Matched Checklist Updates (${log.matchedUpdates.length})',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...log.matchedUpdates.map((u) {
              final id = (u['item_id'] ?? u['id'] ?? '').toString();
              final title = (u['title'] ?? u['item_title'] ?? id).toString();
              final checked = _selectedUpdateIds.contains(id);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceField,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: checked,
                      title: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedUpdateIds.add(id);
                          } else {
                            _selectedUpdateIds.remove(id);
                          }
                        });
                      },
                    ),
                    if (_updateNoteControllers[id] != null)
                      TextField(
                        controller: _updateNoteControllers[id],
                        style: const TextStyle(fontSize: 12.5),
                        decoration: const InputDecoration(
                          labelText: 'Execution notes',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
          ],
          if (log.newItems.isNotEmpty) ...[
            Text(
              'New Checklist Items (${log.newItems.length})',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(log.newItems.length, (i) {
              final item = log.newItems[i];
              final checked = _selectedNewIndices.contains(i);
              final desc = (item['description'] ?? '').toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceField,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: checked,
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _selectedNewIndices.add(i);
                              } else {
                                _selectedNewIndices.remove(i);
                              }
                            });
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _newItemTitleControllers[i],
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'Item title',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (desc.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 4),
                        child: Text(
                          desc,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Discard',
                  isOutlined: true,
                  height: 46,
                  onPressed: busy
                      ? null
                      : () =>
                          context.read<TaskBloc>().add(const ClearAiPreviewEvent()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: CustomButton(
                  text: 'Confirm & Apply',
                  icon: Icons.check_circle_rounded,
                  isLoading: busy,
                  height: 46,
                  onPressed: busy ? null : () => _confirmPreview(log),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard(AiReportLogModel log) {
    final badgeColor = log.isReverted
        ? AppColors.statusWarning
        : log.isApplied
            ? AppColors.statusSuccess
            : AppColors.statusInfo;
    final badgeLabel = log.isReverted
        ? 'Reverted'
        : log.isApplied
            ? 'Applied'
            : (log.status.isNotEmpty ? log.status : 'Processed');

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TaskPill(label: badgeLabel, color: badgeColor),
              const Spacer(),
              if (log.createdAt != null)
                Text(
                  formatTaskDate(log.createdAt, withTime: true),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
          if (log.filename.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              log.filename,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (log.executiveSummary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              log.executiveSummary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (log.isApplied && !log.isReverted && log.uuid.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _revertLog(log),
                icon: const Icon(Icons.undo_rounded, size: 16),
                label: const Text('Undo import'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.statusError,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
