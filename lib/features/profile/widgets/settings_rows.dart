import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';

class SettingsGroupLabel extends StatelessWidget {
  const SettingsGroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: SectionLabel(text));
  }
}

/// Rows on one white card, separated by inset dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final divider = Theme.of(context).colorScheme.outlineVariant;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: divider)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 66, color: divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
    this.valueMuted = false,
    this.showChevron = true,
    this.destructive = false,
    this.busy = false,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final String? subtitle;
  final String? value;
  final bool valueMuted;
  final bool showChevron;
  final bool destructive;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = destructive ? AppColors.danger : AppColors.ink;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              IconBadge(icon: icon, background: iconBackground, foreground: iconForeground, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: foreground,
                        fontWeight: destructive ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 13)),
                  ],
                ),
              ),
              if (value case final value?) ...[
                const SizedBox(width: 8),
                Text(
                  value,
                  style: theme.textTheme.labelLarge?.copyWith(color: valueMuted ? scheme.onSurfaceVariant : AppColors.irisDeep),
                ),
              ],
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else if (showChevron)
                Icon(Icons.chevron_right, color: destructive ? AppColors.danger : scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
