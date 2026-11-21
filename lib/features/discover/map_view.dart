import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../onboarding/models.dart';
import 'discover_providers.dart';
import 'models.dart';
import 'student_card.dart';

const _initialZoom = 13.0;
const _stylePreferenceKey = 'discover_map_style';

/// The look of the map, each from its own tile server with the credit its licence asks for.
enum MapStyle {
  map(
    label: 'Map',
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    maxNativeZoom: 19,
    credit: '© OpenStreetMap',
    creditLabel: 'Map data © OpenStreetMap contributors',
    creditUrl: 'https://www.openstreetmap.org/copyright',
  ),
  terrain(
    label: 'Terrain',
    urlTemplate: 'https://tile.opentopomap.org/{z}/{x}/{y}.png',
    maxNativeZoom: 17,
    credit: '© OpenStreetMap, SRTM · OpenTopoMap',
    creditLabel: 'Map data © OpenStreetMap contributors and SRTM, map style © OpenTopoMap, CC BY-SA',
    creditUrl: 'https://opentopomap.org/about',
  );

  const MapStyle({
    required this.label,
    required this.urlTemplate,
    required this.maxNativeZoom,
    required this.credit,
    required this.creditLabel,
    required this.creditUrl,
  });

  final String label;
  final String urlTemplate;
  final int maxNativeZoom;
  final String credit;
  final String creditLabel;
  final String creditUrl;
}

/// Universities with matching students as pins around the user's campus.
class DiscoverMapView extends ConsumerStatefulWidget {
  const DiscoverMapView({super.key, required this.filters, required this.onSeeAll});

  final DiscoverFilters filters;

  /// Switches to the list, filtered to [University].
  final ValueChanged<University> onSeeAll;

  @override
  ConsumerState<DiscoverMapView> createState() => _DiscoverMapViewState();
}

class _DiscoverMapViewState extends ConsumerState<DiscoverMapView> {
  final _controller = MapController();

  DiscoveryMap? _map;
  var _style = MapStyle.map;
  String? _error;
  var _loading = false;

  // Bumped on every load so a slow response for old filters can't replace a newer one.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _restoreStyle();
  }

  Future<void> _restoreStyle() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_stylePreferenceKey);
      final style = MapStyle.values.where((x) => x.name == saved).firstOrNull;

      if (style != null && mounted) setState(() => _style = style);
    } catch (_) {
      // Without saved preferences the map keeps its default look.
    }
  }

  void _setStyle(MapStyle style) {
    if (style == _style) return;

    setState(() => _style = style);

    SharedPreferences.getInstance().then((prefs) => prefs.setString(_stylePreferenceKey, style.name)).ignore();
  }

  @override
  void didUpdateWidget(covariant DiscoverMapView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mapEquals(_query(oldWidget.filters), _query(widget.filters))) _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static Map<String, dynamic> _query(DiscoverFilters filters) => filters.copyWith(university: () => null).toQuery();

  Future<void> _load() async {
    final generation = ++_generation;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final map = await ref.read(discoverRepositoryProvider).getMap(widget.filters);

      if (mounted && generation == _generation) setState(() => _map = map);
    } catch (e) {
      if (mounted && generation == _generation) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  void _recenter(MapUniversity home) {
    _controller.move(LatLng(home.latitude, home.longitude), _initialZoom);
  }

  Future<void> _open(DiscoveryMap map, MapUniversity university) async {
    if (!university.isInScope) {
      await _showLockedSheet(context, university);
      return;
    }

    final seeAll = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _UniversitySheet(
        university: university,
        isHome: university.id == map.homeUniversityId,
        filters: widget.filters,
        allUniversities: map.allUniversities,
      ),
    );

    if (seeAll == true) widget.onSeeAll(university.university);
  }

  @override
  Widget build(BuildContext context) {
    final map = _map;

    if (map == null) {
      if (_error != null) return _MapMessage(message: _error!, onRetry: _load);

      return const Skeleton(child: SkeletonBox(height: double.infinity, radius: 0));
    }

    final home = map.home;

    if (home == null) {
      return const _MapMessage(message: 'Add your studies to see students around your campus.');
    }

    final center = LatLng(home.latitude, home.longitude);
    final pins = [
      for (final university in map.universities)
        if (university.studentCount > 0 && university.id != home.id) university,
      home,
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: center,
            initialZoom: _initialZoom,
            minZoom: 3,
            maxZoom: 18,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            TileLayer(
              key: ValueKey(_style),
              urlTemplate: _style.urlTemplate,
              maxNativeZoom: _style.maxNativeZoom,
              userAgentPackageName: 'com.campus.campus_mobile',
              // Standard tiles look soft on high-density screens; this loads the next zoom level's tiles instead.
              retinaMode: RetinaMode.isHighDensity(context),
            ),
            if (!map.allUniversities)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: center,
                    radius: map.nearbyRadiusMeters,
                    useRadiusInMeter: true,
                    color: AppColors.iris.withValues(alpha: 0.07),
                    borderColor: AppColors.iris,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final university in pins)
                  Marker(
                    point: LatLng(university.latitude, university.longitude),
                    width: 150,
                    height: 70,
                    alignment: Alignment.topCenter,
                    child: _Pin(
                      university: university,
                      isHome: university.id == home.id,
                      onTap: () => _open(map, university),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (_loading) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 3)),
        Positioned(top: 12, right: 12, child: _StyleSwitch(style: _style, onChanged: _setStyle)),
        Positioned(right: 12, bottom: 8, child: _Attribution(style: _style)),
        Positioned(
          left: 16,
          right: 16,
          bottom: 36,
          child: Row(
            spacing: 10,
            children: [
              Expanded(child: _Summary(map: map)),
              _MapButton(tooltip: 'Back to my campus', icon: Icons.my_location, onPressed: () => _recenter(home)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StyleSwitch extends StatelessWidget {
  const _StyleSwitch({required this.style, required this.onChanged});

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
class _Attribution extends StatelessWidget {
  const _Attribution({required this.style});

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

class _MapButton extends StatelessWidget {
  const _MapButton({required this.tooltip, required this.icon, required this.onPressed});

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

class _Pin extends StatelessWidget {
  const _Pin({required this.university, required this.isHome, required this.onTap});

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

class _Summary extends StatelessWidget {
  const _Summary({required this.map});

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

/// Distance from the user's campus, worded for a sheet's subtitle.
String _distanceLabel(MapUniversity university, {required bool isHome}) {
  if (isHome) return 'Your campus';

  final meters = university.distanceMeters;

  if (meters == null) return university.name;

  return meters < 1000 ? '${meters.round()} m from your campus' : '${(meters / 1000).toStringAsFixed(1)} km from your campus';
}

/// The best matches at one university, with a way into the full list.
class _UniversitySheet extends ConsumerStatefulWidget {
  const _UniversitySheet({
    required this.university,
    required this.isHome,
    required this.filters,
    required this.allUniversities,
  });

  final MapUniversity university;
  final bool isHome;
  final DiscoverFilters filters;
  final bool allUniversities;

  @override
  ConsumerState<_UniversitySheet> createState() => _UniversitySheetState();
}

class _UniversitySheetState extends ConsumerState<_UniversitySheet> {
  static const _shown = 3;

  late Future<PagedResult<StudentSummary>> _students = _fetch();

  Future<PagedResult<StudentSummary>> _fetch() => ref.read(discoverRepositoryProvider).discover(
        widget.filters.copyWith(university: () => widget.university.university),
        page: 1,
        allUniversities: widget.allUniversities,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final university = widget.university;
    final count = university.studentCount;
    final me = ref.watch(sessionProvider).value?.currentEnrollment;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(university.name, style: theme.textTheme.titleLarge?.copyWith(fontSize: 22)),
              const SizedBox(height: 4),
              Text(
                '${_distanceLabel(university, isHome: widget.isHome)} · $count ${count == 1 ? 'student matches' : 'students match'}',
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: FutureBuilder<PagedResult<StudentSummary>>(
                  future: _students,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(ApiException.from(snapshot.error!).message, textAlign: TextAlign.center),
                          TextButton(
                            onPressed: () => setState(() => _students = _fetch()),
                            child: const Text('Try again'),
                          ),
                        ],
                      );
                    }

                    final students = snapshot.data?.items.take(_shown).toList();

                    if (students == null) {
                      return const Skeleton(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [SkeletonCard(height: 84), SkeletonCard(height: 84), SkeletonCard(height: 84)],
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: students.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final student = students[index];

                        return StudentCard(
                          key: ValueKey(student.id),
                          student: student,
                          me: me,
                          onTap: () => context.push('/discover/${student.id}', extra: ProfilePreview.fromSummary(student)),
                        );
                      },
                    );
                  },
                ),
              ),
              if (count > _shown) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: AppColors.ink),
                  child: Text('See all $count students'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showLockedSheet(BuildContext context, MapUniversity university) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      final count = university.studentCount;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(17)),
                    child: const Icon(Icons.lock_outline, color: AppColors.sun),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${university.name} · ${_distanceLabel(university, isHome: false).replaceFirst(' from your campus', ' away')}',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                        Text('Other universities are part of Pro', style: theme.textTheme.titleLarge?.copyWith(fontSize: 21)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'On Free you can find students at your university and at universities within 5 km of it. '
                'With Pro you can meet students at every university.',
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: const Color(0xFFF3EFF7), borderRadius: BorderRadius.circular(18)),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: count == 1 ? '1 student' : '$count students',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' here match your filters'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(backgroundColor: AppColors.ink),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}
