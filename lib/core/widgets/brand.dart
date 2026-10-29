import 'package:flutter/material.dart';

import '../theme.dart';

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

/// A user's photo, or their initial on a highlighter-yellow circle when they have none.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.url, this.radius = 24});

  final String name;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.sun,
      backgroundImage: url == null ? null : NetworkImage(url!),
      child: url == null
          ? Text(
              initial,
              style: TextStyle(fontSize: radius * 0.8, fontWeight: FontWeight.w800, color: AppColors.ink),
            )
          : null,
    );
  }
}

class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5));
  }
}
