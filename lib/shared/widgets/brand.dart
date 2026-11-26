import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';
import 'sized_image.dart';

/// The Campus mark: a tilted highlighter-yellow tile with a graduation cap.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.sun,
          borderRadius: BorderRadius.circular(size * 0.3),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Icon(Icons.school_rounded, size: size * 0.55, color: AppColors.ink),
      ),
    );
  }
}

/// Violet header with highlighter-coloured "stickers", shared by the login and profile screens.
class HeroHeader extends StatelessWidget {
  const HeroHeader({super.key, required this.child, this.padding = const EdgeInsets.all(24)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.iris, AppColors.irisLight],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(top: -48, right: -36, child: _Sticker(size: 150, color: AppColors.sun)),
            const Positioned(bottom: -56, left: -44, child: _Sticker(size: 140, color: AppColors.coral)),
            const Positioned(bottom: 36, right: 40, child: _Sticker(size: 16, color: AppColors.mint)),
            SizedBox(width: double.infinity, child: Padding(padding: padding, child: child)),
          ],
        ),
      ),
    );
  }
}

class _Sticker extends StatelessWidget {
  const _Sticker({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.9), shape: BoxShape.circle),
    );
  }
}

/// Text with a highlighter-pen stroke behind its lower half. Meant for a single line.
class Highlight extends StatelessWidget {
  const Highlight(this.text, {super.key, this.style, this.color = AppColors.sun});

  final String text;
  final TextStyle? style;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.5, 0.5, 0.92, 0.92],
          colors: [Colors.transparent, color, color, Colors.transparent],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(text, style: style),
      ),
    );
  }
}

/// A rounded tile with an icon, used for step headers and info rows.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.background, required this.foreground, this.size = 40});

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// A user's photo, or their initial on a soft coloured circle when they have none.
/// The colour comes from the name, so a person looks the same everywhere.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.url, this.radius = 24});

  static const _palette = [
    (AppColors.sun, AppColors.ink),
    (AppColors.mintContainer, AppColors.onMintContainer),
    (Color(0xFFFFE1E4), Color(0xFF5A0E18)),
    (Color(0xFFE7E4FF), Color(0xFF1A1266)),
  ];

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    final (background, foreground) = _palette[trimmed.codeUnits.fold(0, (sum, unit) => sum + unit) % _palette.length];

    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      // The photo is drawn over the initials, so a missing or broken image falls back to them.
      foregroundImage: url == null ? null : sizedNetworkImage(context, url!, radius * 2),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: Text(
        initial,
        style: GoogleFonts.bricolageGrotesque(
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

/// A group's avatar: a rounded square, so groups read differently from people at a glance.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({super.key, this.size = 56, this.url, this.background, this.foreground});

  final double size;

  /// The group's photo; the group icon is shown without one, or if it can't be loaded.
  final String? url;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(size * 0.34);

    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background ?? scheme.primaryContainer, borderRadius: radius),
      child: Icon(Icons.groups_2_outlined, size: size * 0.46, color: foreground ?? scheme.onPrimaryContainer),
    );

    if (url == null) return placeholder;

    return ClipRRect(
      borderRadius: radius,
      child: Image(
        image: sizedNetworkImage(context, url!, size),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 18, this.color = AppColors.iris});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(message: 'Verified student', child: Icon(Icons.verified, size: size, color: color));
  }
}

/// A small pill of text, used for match tags, roles and statuses.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.label, required this.background, required this.foreground});

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A small all-caps heading that introduces a section.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      text.toUpperCase(),
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }
}

/// An entry for a popup menu: an icon and a label, in red when it can't be undone.
PopupMenuItem<void> menuItem({
  required IconData icon,
  required String label,
  required VoidCallback onTap,
  bool destructive = false,
}) {
  final color = destructive ? AppColors.danger : AppColors.ink;

  return PopupMenuItem<void>(
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: color)),
      ],
    ),
  );
}

class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    // Buttons set the icon colour to their foreground, so the spinner stays visible on any fill.
    return SizedBox(
      width: 22,
      height: 22,
      child: CircularProgressIndicator(strokeWidth: 2.5, color: IconTheme.of(context).color),
    );
  }
}
