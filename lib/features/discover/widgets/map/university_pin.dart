import 'package:flutter/material.dart';

import '../../../../core/theme.dart';
import '../../data/models.dart';

class UniversityPin extends StatelessWidget {
  const UniversityPin({super.key, required this.university, required this.isHome, required this.onTap});

  final MapUniversity university;
  final bool isHome;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locked = !university.isInScope;

    final (background, foreground, border) = isHome
        ? (AppColors.iris, Colors.white, AppColors.iris)
        : locked
            ? (const Color(0xFFF3EFF7), scheme.onSurfaceVariant, scheme.outline)
            : (Colors.white, AppColors.ink, scheme.outline);

    final count = university.studentCount;
    final description = locked
        ? '${university.name}, outside your area, part of Pro'
        : '${university.name}${isHome ? ', your campus' : ''}, $count ${count == 1 ? 'student' : 'students'}';

    return Semantics(
      button: true,
      label: description,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              isHome ? 'Your campus' : university.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: isHome ? AppColors.irisDeep : AppColors.ink,
                shadows: const [Shadow(color: Colors.white, blurRadius: 3), Shadow(color: Colors.white, blurRadius: 3)],
              ),
            ),
            const SizedBox(height: 2),
            Container(
              height: isHome ? 36 : 32,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isHome) ...[
                    const Icon(Icons.school_outlined, size: 16, color: Colors.white),
                    const SizedBox(width: 5),
                  ],
                  if (locked) ...[
                    Icon(Icons.lock_outline, size: 14, color: foreground),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    locked ? 'Pro' : '$count',
                    style: theme.textTheme.titleSmall?.copyWith(color: foreground, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            CustomPaint(size: const Size(12, 7), painter: _PointerPainter(color: background)),
          ],
        ),
      ),
    );
  }
}

class _PointerPainter extends CustomPainter {
  const _PointerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PointerPainter oldDelegate) => oldDelegate.color != color;
}
