import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme.dart';
import '../../data/models.dart';
import 'map_view.dart';

class MapStyleSwitch extends StatelessWidget {
  const MapStyleSwitch({super.key, required this.style, required this.onChanged});

  final MapStyle style;
  final ValueChanged<MapStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in MapStyle.values)
              Semantics(
                button: true,
                selected: option == style,
                child: InkWell(
                  onTap: () => onChanged(option),
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: option == style ? AppColors.ink : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      option.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: option == style ? Colors.white : AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The credit the map's licence requires, kept small.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key, required this.style});

  final MapStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      link: true,
      label: style.creditLabel,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => launchUrl(Uri.parse(style.creditUrl)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            style.credit,
            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontSize: 11),
          ),
        ),
      ),
    );
  }
}

class MapButton extends StatelessWidget {
  const MapButton({super.key, required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(18),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(fixedSize: const Size(52, 52)),
        icon: Icon(icon, color: AppColors.ink),
      ),
    );
  }
}

class MapSummary extends StatelessWidget {
  const MapSummary({super.key, required this.map});

  final DiscoveryMap map;

  @override
  Widget build(BuildContext context) {
    final inScope = map.universities.where((x) => x.isInScope && x.studentCount > 0).toList();
    final total = inScope.fold(0, (sum, x) => sum + x.studentCount);
    final people = total == 1 ? '1 student' : '$total students';
    final where = map.allUniversities
        ? (inScope.length == 1 ? 'at 1 university' : 'at ${inScope.length} universities')
        : 'within ${(map.nearbyRadiusMeters / 1000).round()} km of your campus';

    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(color: AppColors.iris, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: people, style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: ' $where'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
