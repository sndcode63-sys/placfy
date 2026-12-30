import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';

Color taskStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'completed':
      return AppColors.statusSuccess;
    case 'in_progress':
      return AppColors.statusInfo;
    case 'cancelled':
      return AppColors.statusError;
    case 'pending':
    default:
      return AppColors.statusWarning;
  }
}

Color taskPriorityColor(String priority) {
  switch (priority.toLowerCase()) {
    case 'urgent':
      return AppColors.statusError;
    case 'high':
      return const Color(0xFFEA580C);
    case 'low':
      return AppColors.textMuted;
    case 'medium':
    default:
      return AppColors.primary;
  }
}

String formatTaskElapsed(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final h = safe ~/ 3600;
  final m = (safe % 3600) ~/ 60;
  final s = safe % 60;
  if (h > 0) {
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String formatTaskDate(DateTime? dt, {bool withTime = false}) {
  if (dt == null) return '—';
  final local = dt.toLocal();
  return withTime
      ? DateFormat('d MMM, h:mm a').format(local)
      : DateFormat('d MMM yyyy').format(local);
}

class TaskPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const TaskPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tint(color, 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.tint(color, 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class TaskProgressBar extends StatelessWidget {
  final int progress;
  final Color? color;
  final double height;

  const TaskProgressBar({
    super.key,
    required this.progress,
    this.color,
    this.height = 7,
  });

  @override
  Widget build(BuildContext context) {
    final value = (progress.clamp(0, 100)) / 100.0;
    final barColor = color ??
        (progress >= 100
            ? AppColors.statusSuccess
            : progress > 0
                ? AppColors.primary
                : AppColors.borderSubtle);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, _) => LinearProgressIndicator(
          value: animatedValue,
          minHeight: height,
          backgroundColor: AppColors.surfaceField,
          valueColor: AlwaysStoppedAnimation<Color>(barColor),
        ),
      ),
    );
  }
}

void showSuccessSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: AppColors.statusSuccessBg,
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.statusSuccess, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
