import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/map_pin_builder.dart';
import 'package:localbusiness/widgets/location_provider.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class _RouteStep {
  final String instruction;
  final double distanceMeters;

  const _RouteStep({required this.instruction, required this.distanceMeters});
}

/// Unified in-app directions screen used by every business listing.
/// Fetches real road-following polylines, distance, ETA, and turn-by-turn
/// instructions directly inside the app via OSRM, with Drive/Walk switching
/// and graceful offline fallback. External Google Maps is kept strictly optional.
class DirectionsMapPage extends StatefulWidget {
  final LatLng businessPosition;
  final String businessName;
  final String category;
  final String city;
  final String landmark;
  final LatLng? initialUserPosition;

  const DirectionsMapPage({
    super.key,
    required this.businessPosition,
    required this.businessName,
    this.category = '',
    this.city = '',
    this.landmark = '',
    this.initialUserPosition,
  });

  @override
  State<DirectionsMapPage> createState() => _DirectionsMapPageState();
}

class _DirectionsMapPageState extends State<DirectionsMapPage> {
  GoogleMapController? _mapController;
  LatLng? _userPosition;
  BitmapDescriptor? _destIcon;
  BitmapDescriptor? _userIcon;
  String? _mapStyle;

  String _profile = 'driving'; // 'driving' or 'foot'
  List<LatLng> _routePoints = [];
  List<_RouteStep> _steps = [];
  double? _routeDistanceMeters;
  double? _routeDurationSeconds;
  bool _loadingRoute = false;
  bool _isRoadRoute = false;
  bool _showSteps = false;

  @override
  void initState() {
    super.initState();
    _userPosition = widget.initialUserPosition;
    _initAssets();
    _resolveUserLocation();
  }

  Future<void> _initAssets() async {
    try {
      final results = await Future.wait([
        MapPinBuilder.destinationPin(selected: true),
        MapPinBuilder.userPin(),
        rootBundle.loadString('assets/map_style.json').catchError((_) => ''),
      ]);
      if (!mounted) return;
      setState(() {
        _destIcon = results[0] as BitmapDescriptor;
        _userIcon = results[1] as BitmapDescriptor;
        final style = (results[2] as String).trim();
        _mapStyle = style.isNotEmpty ? style : null;
      });
    } catch (e) {
      debugPrint('DirectionsMapPage asset init failed: $e');
    }
  }

  Future<void> _resolveUserLocation() async {
    if (_userPosition != null) {
      _fetchRoadRoute();
      return;
    }
    final lp = Provider.of<LocationProvider>(context, listen: false);
    final cached = lp.currentPosition;
    if (cached != null) {
      if (mounted) {
        setState(() => _userPosition = LatLng(cached.latitude, cached.longitude));
        _fetchRoadRoute();
      }
      return;
    }
    final fetched = await lp.tryFetchLocation();
    if (!mounted || fetched == null) return;
    setState(() => _userPosition = LatLng(fetched.latitude, fetched.longitude));
    _fetchRoadRoute();
  }

  Future<void> _fetchRoadRoute() async {
    final origin = _userPosition;
    if (origin == null) return;
    setState(() => _loadingRoute = true);

    final dest = widget.businessPosition;
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/$_profile/'
      '${origin.longitude},${origin.latitude};'
      '${dest.longitude},${dest.latitude}'
      '?overview=full&geometries=geojson&steps=true',
    );

    try {
      final resp = await http.get(url).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final routes = (decoded['routes'] as List<dynamic>?) ?? const [];
        if (routes.isNotEmpty) {
          final first = routes.first as Map<String, dynamic>;
          final geom = first['geometry'] as Map<String, dynamic>?;
          final coords = (geom?['coordinates'] as List<dynamic>?) ?? const [];
          final pts = coords
              .whereType<List>()
              .where((c) => c.length >= 2)
              .map(
                (c) => LatLng(
                  (c[1] as num).toDouble(),
                  (c[0] as num).toDouble(),
                ),
              )
              .toList();

          final parsedSteps = <_RouteStep>[];
          final legs = (first['legs'] as List<dynamic>?) ?? const [];
          for (final leg in legs.whereType<Map<String, dynamic>>()) {
            final rawSteps = (leg['steps'] as List<dynamic>?) ?? const [];
            for (final s in rawSteps.whereType<Map<String, dynamic>>()) {
              final maneuver = s['maneuver'] as Map<String, dynamic>? ?? {};
              final type = (maneuver['type'] ?? '').toString();
              final modifier = (maneuver['modifier'] ?? '').toString();
              final road = (s['name'] ?? '').toString().trim();
              final dist = (s['distance'] as num?)?.toDouble() ?? 0;
              final instr = _buildInstruction(type, modifier, road);
              if (instr.isNotEmpty) {
                parsedSteps.add(
                  _RouteStep(instruction: instr, distanceMeters: dist),
                );
              }
            }
          }

          if (!mounted) return;
          setState(() {
            _routePoints = pts.isNotEmpty ? pts : [origin, dest];
            _routeDistanceMeters = (first['distance'] as num?)?.toDouble();
            _routeDurationSeconds = (first['duration'] as num?)?.toDouble();
            _steps = parsedSteps;
            _isRoadRoute = pts.isNotEmpty;
            _loadingRoute = false;
          });
          _fitBounds();
          return;
        }
      }
    } catch (e) {
      debugPrint('In-app road routing fallback: $e');
    }

    if (!mounted) return;
    final straight = Geolocator.distanceBetween(
      origin.latitude,
      origin.longitude,
      dest.latitude,
      dest.longitude,
    );
    setState(() {
      _routePoints = [origin, dest];
      _routeDistanceMeters = straight;
      _routeDurationSeconds =
          _profile == 'foot' ? (straight / 1.33) : (straight / 6.7);
      _steps = const [];
      _isRoadRoute = false;
      _loadingRoute = false;
    });
    _fitBounds();
  }

  String _buildInstruction(String type, String modifier, String road) {
    final target = road.isNotEmpty ? ' onto $road' : '';
    final mod = modifier.isNotEmpty ? ' $modifier' : '';
    switch (type) {
      case 'depart':
        return road.isNotEmpty ? 'Head out on $road' : 'Start moving';
      case 'arrive':
        return 'Arrive at ${widget.businessName}';
      case 'turn':
      case 'continue':
      case 'new name':
        return 'Turn$mod$target'.trim();
      case 'roundabout':
      case 'rotary':
        return 'Take the roundabout$target';
      case 'merge':
      case 'fork':
        return 'Keep$mod$target';
      default:
        return road.isNotEmpty ? 'Continue on $road' : '';
    }
  }

  void _fitBounds() {
    final ctrl = _mapController;
    if (ctrl == null) return;
    final pts = _routePoints.isNotEmpty
        ? _routePoints
        : [
            widget.businessPosition,
            if (_userPosition != null) _userPosition!,
          ];
    if (pts.length == 1) {
      ctrl.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: pts.first, zoom: 15.5),
        ),
      );
      return;
    }
    var minLat = pts.first.latitude;
    var maxLat = pts.first.latitude;
    var minLng = pts.first.longitude;
    var maxLng = pts.first.longitude;
    for (final p in pts) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    if (minLat == maxLat && minLng == maxLng) {
      ctrl.animateCamera(CameraUpdate.newLatLngZoom(pts.first, 15.5));
      return;
    }
    ctrl.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        78,
      ),
    );
  }

  Future<void> _launchExternalMaps() async {
    final lat = widget.businessPosition.latitude;
    final lng = widget.businessPosition.longitude;
    final mode = _profile == 'foot' ? 'walking' : 'driving';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=$mode',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      Sonner.error(context, 'Could not open external maps app.');
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double seconds) {
    final mins = (seconds / 60).ceil().clamp(1, 300);
    if (mins < 60) return '$mins min';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('business'),
        position: widget.businessPosition,
        icon: _destIcon ?? BitmapDescriptor.defaultMarker,
        anchor: const Offset(0.5, 0.92),
        infoWindow: InfoWindow(
          title: widget.businessName,
          snippet: widget.landmark.isNotEmpty
              ? widget.landmark
              : (widget.city.isNotEmpty ? widget.city : widget.category),
        ),
      ),
      if (_userPosition != null)
        Marker(
          markerId: const MarkerId('user'),
          position: _userPosition!,
          icon: _userIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          anchor: const Offset(0.5, 0.5),
          infoWindow: const InfoWindow(title: 'Your Location'),
        ),
    };

    final polylines = <Polyline>{
      if (_routePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('route'),
          color: const Color(0xFF9A5A2B),
          width: _isRoadRoute ? 5 : 4,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          patterns: _isRoadRoute
              ? const []
              : [PatternItem.dash(18), PatternItem.gap(10)],
          points: _routePoints,
        ),
    };

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: Material(
            color: scheme.surface.withValues(alpha: 0.94),
            shape: const CircleBorder(),
            elevation: 2,
            child: IconButton(
              tooltip: 'Back',
              icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Material(
              color: scheme.surface.withValues(alpha: 0.94),
              shape: const CircleBorder(),
              elevation: 2,
              child: IconButton(
                tooltip: 'Center route',
                icon: Icon(Icons.my_location_rounded, color: scheme.onSurface),
                onPressed: _fitBounds,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Material(
              color: scheme.surface.withValues(alpha: 0.94),
              shape: const CircleBorder(),
              elevation: 2,
              child: IconButton(
                tooltip: 'Open in Google Maps',
                icon: Icon(Icons.open_in_new_rounded, color: scheme.onSurface, size: 20),
                onPressed: _launchExternalMaps,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            style: _mapStyle,
            initialCameraPosition: CameraPosition(
              target: widget.businessPosition,
              zoom: 14.5,
            ),
            padding: EdgeInsets.only(
              bottom: (_showSteps ? 340 : 210) + sysBottom,
              top: 84,
            ),
            markers: markers,
            polylines: polylines,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (ctrl) {
              _mapController = ctrl;
              Future.delayed(const Duration(milliseconds: 220), () {
                if (mounted) _fitBounds();
              });
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + sysBottom,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outline),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.category.isNotEmpty)
                              Text(
                                widget.category.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  color: accent,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              widget.businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.display(context, size: 20),
                            ),
                            if (widget.landmark.isNotEmpty ||
                                widget.city.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                widget.landmark.isNotEmpty
                                    ? widget.landmark
                                    : widget.city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_loadingRoute)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          ),
                        )
                      else if (_routeDistanceMeters != null &&
                          _routeDurationSeconds != null) ...[
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _formatDuration(_routeDurationSeconds!),
                              style: AppTypography.numeric(
                                context,
                                size: 19,
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              _formatDistance(_routeDistanceMeters!),
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Clean Drive / Walk underline switcher
                  Row(
                    children: [
                      _ModeTab(
                        icon: Icons.directions_car_outlined,
                        label: 'Drive',
                        selected: _profile == 'driving',
                        accent: accent,
                        onTap: () {
                          if (_profile == 'driving') return;
                          setState(() => _profile = 'driving');
                          _fetchRoadRoute();
                        },
                      ),
                      const SizedBox(width: 18),
                      _ModeTab(
                        icon: Icons.directions_walk_rounded,
                        label: 'Walk',
                        selected: _profile == 'foot',
                        accent: accent,
                        onTap: () {
                          if (_profile == 'foot') return;
                          setState(() => _profile = 'foot');
                          _fetchRoadRoute();
                        },
                      ),
                      const Spacer(),
                      if (_steps.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () {
                            setState(() => _showSteps = !_showSteps);
                            Future.delayed(
                              const Duration(milliseconds: 120),
                              () {
                                if (mounted) _fitBounds();
                              },
                            );
                          },
                          icon: Icon(
                            _showSteps
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.turn_right_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _showSteps ? 'Hide steps' : '${_steps.length} steps',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_showSteps && _steps.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Divider(height: 1, color: scheme.outline),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 150),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(top: 8),
                        itemCount: _steps.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: scheme.outline.withValues(alpha: 0.5),
                        ),
                        itemBuilder: (_, i) {
                          final step = _steps[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    step.instruction,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (step.distanceMeters > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatDistance(step.distanceMeters),
                                    style: AppTypography.numeric(
                                      context,
                                      size: 11,
                                      weight: FontWeight.w500,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ModeTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? accent : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
