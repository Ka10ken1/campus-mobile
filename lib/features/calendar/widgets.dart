import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import 'date_format.dart';
import 'models.dart';

/// A tappable field showing a label and a picked value, for dates and times.
class PickTile extends StatelessWidget {
  const PickTile({super.key, required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: label,
      value: value,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outline),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: scheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Overlapping avatars, with a "+N" circle when there are more than [max].
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.people, this.max = 4, this.radius = 14});

  final List<SessionParticipant> people;
  final int max;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return const SizedBox.shrink();

    final shown = people.take(max).toList();
    final extra = people.length - shown.length;
    final overlap = radius * 1.35;
    final count = shown.length + (extra > 0 ? 1 : 0);

    return SizedBox(
      width: radius * 2 + overlap * (count - 1),
      height: radius * 2 + 4,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: overlap * i,
              top: 0,
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: UserAvatar(name: shown[i].displayName, url: shown[i].avatarUrl, radius: radius),
                ),
              ),
            ),
          if (extra > 0)
            Positioned(
              left: overlap * shown.length,
              top: 0,
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: CircleAvatar(
                    radius: radius,
                    backgroundColor: AppColors.ink,
                    child: Text(
                      '+$extra',
                      style: TextStyle(color: Colors.white, fontSize: radius * 0.8, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

(Color, Color) rsvpColors(RsvpStatus status) => switch (status) {
  RsvpStatus.going => (AppColors.mintContainer, AppColors.onMintContainer),
  RsvpStatus.maybe => (const Color(0xFFFFEDB8), const Color(0xFF3D2E00)),
  RsvpStatus.declined => (const Color(0xFFFFE1E4), const Color(0xFF5A0E18)),
  RsvpStatus.invited => (const Color(0xFFE7E4FF), const Color(0xFF1A1266)),
};

IconData rsvpIcon(RsvpStatus status) => switch (status) {
  RsvpStatus.going => Icons.check_circle_rounded,
  RsvpStatus.maybe => Icons.help_rounded,
  RsvpStatus.declined => Icons.cancel_rounded,
  RsvpStatus.invited => Icons.mail_rounded,
};

/// The day a session happens on, as a highlighter-yellow tile.
class DateBlock extends StatelessWidget {
  const DateBlock({super.key, required this.date, this.muted = false});

  final DateTime date;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final foreground = muted ? Theme.of(context).colorScheme.onSurfaceVariant : AppColors.ink;

    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: muted ? Theme.of(context).colorScheme.outlineVariant : AppColors.sun,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            monthShort(date).toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: foreground),
          ),
          Text(
            '${date.day}',
            style: GoogleFonts.bricolageGrotesque(
              fontSize: 26,
              height: 1.05,
              fontWeight: FontWeight.w800,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class RsvpChip extends StatelessWidget {
  const RsvpChip({super.key, required this.status});

  final RsvpStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = rsvpColors(status);

    return InfoChip(label: status.label, background: background, foreground: foreground);
  }
}

/// A study session as a card: when, where, who is coming and my own answer.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.session, required this.onTap});

  final StudySession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canceled = session.isCanceled;
    final going = session.withStatus(RsvpStatus.going);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DateBlock(date: session.startsAt, muted: canceled),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            decoration: canceled ? TextDecoration.lineThrough : null,
                            color: canceled ? scheme.onSurfaceVariant : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _Line(
                          icon: Icons.schedule_rounded,
                          text:
                              '${formatShortDate(session.startsAt)} · ${formatTimeRange(session.startsAt, session.endsAt)}',
                        ),
                        const SizedBox(height: 3),
                        _Line(
                          icon: session.isOnline ? Icons.videocam_outlined : Icons.place_outlined,
                          text: session.place,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  AvatarStack(people: going),
                  if (going.isNotEmpty) const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      going.isEmpty ? 'No one yet' : '${going.length} going',
                      style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (canceled)
                    InfoChip(label: 'Canceled', background: scheme.outlineVariant, foreground: scheme.onSurfaceVariant)
                  else if (session.myStatus != null && session.myStatus != RsvpStatus.invited)
                    RsvpChip(status: session.myStatus!)
                  else
                    const InfoChip(label: 'Respond', background: AppColors.ink, foreground: Colors.white),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// Going / Maybe / Can't go as three large buttons.
class RsvpSelector extends StatelessWidget {
  const RsvpSelector({super.key, required this.current, required this.onChanged, this.busy = false});

  final RsvpStatus? current;
  final ValueChanged<RsvpStatus> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final status in RsvpStatus.answers) ...[
          if (status != RsvpStatus.answers.first) const SizedBox(width: 10),
          Expanded(
            child: _RsvpButton(
              status: status,
              selected: current == status,
              onTap: busy ? null : () => onChanged(status),
            ),
          ),
        ],
      ],
    );
  }
}

class _RsvpButton extends StatelessWidget {
  const _RsvpButton({required this.status, required this.selected, required this.onTap});

  final RsvpStatus status;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = rsvpColors(status);

    return Semantics(
      button: true,
      selected: selected,
      label: status.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? background : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? foreground : scheme.outline, width: selected ? 2 : 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(rsvpIcon(status), color: selected ? foreground : scheme.onSurfaceVariant),
              const SizedBox(height: 4),
              Text(
                status.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? foreground : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
