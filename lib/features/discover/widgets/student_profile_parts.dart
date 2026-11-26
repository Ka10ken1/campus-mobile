import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/skeleton.dart';
import '../data/models.dart';

class SelfViewNotice extends StatelessWidget {
  const SelfViewNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, size: 20, color: scheme.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This is how other students see your profile.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The profile's header from [preview] when there is one, with placeholders for everything still loading.
class ProfileLoading extends StatelessWidget {
  const ProfileLoading({super.key, required this.preview});

  final ProfilePreview? preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = this.preview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, shape: BoxShape.circle),
          child: preview == null
              ? const Skeleton(child: SkeletonCircle(size: 88))
              : UserAvatar(name: preview.displayName, url: preview.avatarUrl, radius: 44),
        ),
        const SizedBox(height: 10),
        if (preview == null)
          const Skeleton(child: SkeletonLine(widthFactor: 0.6, height: 26))
        else
          Text(preview.displayName, style: theme.textTheme.headlineSmall?.copyWith(fontSize: 28)),
        const SizedBox(height: 8),
        if (preview?.headline case final headline?) ...[
          Text(headline, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
          if (preview?.universityName case final university?) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.account_balance_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    university,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ] else
          const Skeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLine(widthFactor: 0.7, height: 14),
                SizedBox(height: 8),
                SkeletonLine(widthFactor: 0.5),
              ],
            ),
          ),
        const SizedBox(height: 18),
        const Skeleton(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 48, radius: 24),
              SizedBox(height: 26),
              SkeletonLine(widthFactor: 0.25, height: 14),
              SizedBox(height: 12),
              SkeletonLine(),
              SizedBox(height: 8),
              SkeletonLine(widthFactor: 0.85),
              SizedBox(height: 8),
              SkeletonLine(widthFactor: 0.6),
              SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SkeletonBox(width: 80, height: 32, radius: 16),
                  SkeletonBox(width: 110, height: 32, radius: 16),
                  SkeletonBox(width: 64, height: 32, radius: 16),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ProfileCover extends StatelessWidget {
  const ProfileCover({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Container(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Stack(
          children: [
            Positioned(
              top: -50,
              right: -30,
              child: Container(
                width: 160,
                height: 160,
                decoration: const BoxDecoration(color: AppColors.sun, shape: BoxShape.circle),
              ),
            ),
            Positioned(
              bottom: -60,
              left: 120,
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(color: AppColors.mintContainer, shape: BoxShape.circle),
              ),
            ),
            Positioned(
              bottom: 30,
              right: 120,
              child: Container(
                width: 14,
                height: 14,
                decoration: const BoxDecoration(color: AppColors.coral, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
