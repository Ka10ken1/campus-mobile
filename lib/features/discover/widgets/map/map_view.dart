import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme.dart';
import '../../../../shared/models/enrollment.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/status_view.dart';
import '../../data/models.dart';
import '../../discover_providers.dart';
import 'map_controls.dart';
import 'university_pin.dart';
import 'university_sheet.dart';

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
      await showLockedUniversitySheet(context, university);
      return;
    }

    final seeAll = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => UniversitySheet(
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
      if (_error != null) return ErrorRetryView(icon: Icons.map_outlined, message: _error!, onRetry: _load);

      return const Skeleton(child: SkeletonBox(height: double.infinity, radius: 0));
    }

    final home = map.home;

    if (home == null) {
      return const StatusView(icon: Icons.map_outlined, message: 'Add your studies to see students around your campus.');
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
                    child: UniversityPin(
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
        Positioned(top: 12, right: 12, child: MapStyleSwitch(style: _style, onChanged: _setStyle)),
        Positioned(right: 12, bottom: 8, child: MapAttribution(style: _style)),
        Positioned(
          left: 16,
          right: 16,
          bottom: 36,
          child: Row(
            spacing: 10,
            children: [
              Expanded(child: MapSummary(map: map)),
              MapButton(tooltip: 'Back to my campus', icon: Icons.my_location, onPressed: () => _recenter(home)),
            ],
          ),
        ),
      ],
    );
  }
}
