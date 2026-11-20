import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import 'models.dart';

(Color, Color) confidenceColors(TopicConfidence confidence) => switch (confidence) {
  TopicConfidence.notStarted => (const Color(0xFFEDE8F2), const Color(0xFF4A4666)),
  TopicConfidence.shaky => (const Color(0xFFFFE1E4), const Color(0xFF5A0E18)),
  TopicConfidence.okay => (const Color(0xFFFFEDB8), const Color(0xFF3D2E00)),
  TopicConfidence.confident => (AppColors.mintContainer, AppColors.onMintContainer),
};

class ConfidenceChip extends StatelessWidget {
  const ConfidenceChip(this.confidence, {super.key});

  final TopicConfidence confidence;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = confidenceColors(confidence);

    return InfoChip(label: confidence.label, background: background, foreground: foreground);
  }
}

class KindChip extends StatelessWidget {
  const KindChip(this.plan, {super.key});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final exam = plan.kind == StudyPlanKind.exam;
    final examDate = plan.examDate;

    return InfoChip(
      label: exam && examDate != null ? 'Exam · ${formatDay(examDate)}' : plan.kind.label,
      background: exam ? const Color(0xFFFFE1E4) : AppColors.mintContainer,
      foreground: exam ? const Color(0xFF5A0E18) : AppColors.onMintContainer,
    );
  }
}

/// A bar split by how many topics sit at each confidence level.
class ConfidenceBar extends StatelessWidget {
  const ConfidenceBar(this.counts, {super.key});

  final ConfidenceCounts counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.total;

    return Semantics(
      label: '${counts.confident} of $total topics confident',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: 8,
          child: total == 0
              ? const ColoredBox(color: Color(0xFFEDE8F2))
              : Row(
                  children: [
                    for (final (count, color) in [
                      (counts.confident, AppColors.mint),
                      (counts.okay, AppColors.sun),
                      (counts.shaky, AppColors.coral),
                      (counts.notStarted, const Color(0xFFEDE8F2)),
                    ])
                      if (count > 0) Expanded(flex: count, child: ColoredBox(color: color)),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A big number with a short caption, on a soft coloured tile.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.caption, required this.background, required this.foreground});

  final String value;
  final String caption;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.titleLarge?.copyWith(color: foreground)),
          Text(caption, style: theme.textTheme.labelMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _shortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Fri, Dec 4".
String formatDay(DateTime date) => '${_shortDays[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

String formatWeekdays(List<int> weekdays) => ([...weekdays]..sort()).map((x) => _shortDays[x - 1]).join(' · ');

String formatMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;

  if (hours == 0) return '$rest min';
  if (rest == 0) return '$hours h';

  return '$hours h $rest min';
}

/// When a topic was last studied, relative to [today].
String lastStudiedLabel(DateTime? date, DateTime today) {
  if (date == null) return 'not studied yet';

  final days = DateTime(today.year, today.month, today.day).difference(date).inDays;

  return switch (days) {
    <= 0 => 'studied today',
    1 => 'studied yesterday',
    < 7 => 'studied ${_shortDays[date.weekday - 1]}',
    _ => 'studied $days days ago',
  };
}

/// A one-line summary of where a plan stands.
String scheduleLabel(StudyPlan plan) {
  final progress = plan.progress;

  if (plan.isLocked) return 'Read-only on your current tier';
  if (!plan.isActive) return plan.completedAt != null ? 'Completed' : 'Archived';

  return switch (progress.status) {
    ScheduleStatus.examPassed => 'Exam day has passed',
    ScheduleStatus.notEnoughTime => 'Needs ${formatMinutes(progress.requiredMinutesPerDay ?? 0)} a day to finish',
    ScheduleStatus.behind => '${progress.daysBehind} ${progress.daysBehind == 1 ? 'day' : 'days'} behind',
    ScheduleStatus.onTrack => 'On track',
  };
}

/// Four buttons for how well a topic is known.
class ConfidencePicker extends StatelessWidget {
  const ConfidencePicker({super.key, required this.value, required this.onChanged});

  final TopicConfidence value;
  final ValueChanged<TopicConfidence>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        for (final confidence in TopicConfidence.values) ...[
          if (confidence != TopicConfidence.notStarted) const SizedBox(width: 6),
          Expanded(
            child: Builder(
              builder: (context) {
                final selected = confidence == value;
                final (background, foreground) = confidenceColors(confidence);

                return Semantics(
                  selected: selected,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onChanged == null ? null : () => onChanged!(confidence),
                    child: Ink(
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected ? background : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: selected ? foreground : scheme.outline, width: selected ? 2 : 1),
                      ),
                      child: Center(
                        child: Text(
                          confidence.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? foreground : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
