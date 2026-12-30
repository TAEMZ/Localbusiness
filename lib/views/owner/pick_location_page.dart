import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/map_pin_builder.dart';
import 'package:localbusiness/views/user/location_utils.dart';
import 'package:localbusiness/widgets/location_provider.dart';
import 'package:provider/provider.dart';

class PickLocationPage extends StatefulWidget {
  final LatLng? initialLocation;

  const PickLocationPage({super.key, this.initialLocation});

  @override
  State<PickLocationPage> createState() => _PickLocationPageState();
}

class _PickLocationPageState extends State<PickLocationPage> {
  // Addis Ababa fallback used only if GPS permission/service is unavailable.
  static const _addisFallback = LatLng(9.0054, 38.7636);

  LatLng? _selectedLocation;
  GoogleMapController? _mapController;
  String _selectedAddress = 'Tap anywhere on the map to pin location';
  String? _mapStyle;
  BitmapDescriptor? _pinIcon;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _loadAssets();
    _initializeLocation();
  }

  Future<void> _loadAssets() async {
    try {
      final results = await Future.wait([
        rootBundle.loadString('assets/map_style.json').catchError((_) => ''),
        MapPinBuilder.destinationPin(selected: true),
      ]);
      if (!mounted) return;
      setState(() {
        final style = (results[0] as String).trim();
        _mapStyle = style.isNotEmpty ? style : null;
        _pinIcon = results[1] as BitmapDescriptor;
      });
    } catch (_) {}
  }

  Future<LatLng?> _fetchUserGps({bool requestIfDenied = true}) async {
    final lp = Provider.of<LocationProvider>(context, listen: false);
    if (lp.currentPosition != null && !requestIfDenied) {
      return LatLng(
        lp.currentPosition!.latitude,
        lp.currentPosition!.longitude,
      );
    }
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestIfDenied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.high),
        );
        return LatLng(pos.latitude, pos.longitude);
      }
    } catch (_) {}
    if (lp.currentPosition != null) {
      return LatLng(
        lp.currentPosition!.latitude,
        lp.currentPosition!.longitude,
      );
    }
    return null;
  }

  Future<void> _initializeLocation() async {
    LatLng start;
    if (widget.initialLocation != null) {
      start = widget.initialLocation!;
    } else {
      final gps = await _fetchUserGps();
      start = gps ?? _addisFallback;
    }

    if (!mounted) return;
    setState(() => _selectedLocation = start);
    _updateAddress(start);
  }

  Future<void> _recenterOnUser() async {
    setState(() => _locating = true);
    final gps = await _fetchUserGps();
    if (!mounted) return;
    setState(() => _locating = false);
    if (gps == null) return;
    setState(() => _selectedLocation = gps);
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(CameraPosition(target: gps, zoom: 16)),
    );
    _updateAddress(gps);
  }

  Future<void> _updateAddress(LatLng location) async {
    setState(() => _selectedAddress = 'Resolving address...');
    try {
      final address = await LocationUtils.getLocationName(
        location.latitude,
        location.longitude,
      );
      if (!mounted) return;
      setState(() => _selectedAddress = address);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _selectedAddress =
            '${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}',
      );
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final localization = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          localization.pick_location,
          style: AppTypography.display(context, size: 20),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: _selectedLocation == null
          ? Center(child: CircularProgressIndicator(color: accent))
          : Stack(
              children: [
                GoogleMap(
                  style: _mapStyle,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  onMapCreated: (controller) {
                    _mapController = controller;
                    if (_selectedLocation != null) {
                      controller.moveCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(
                            target: _selectedLocation!,
                            zoom: 15.6,
                          ),
                        ),
                      );
                    }
                  },
                  initialCameraPosition: CameraPosition(
                    target: _selectedLocation!,
                    zoom: 15.6,
                  ),
                  markers: {
                    Marker(
                      markerId: const MarkerId('selected'),
                      position: _selectedLocation!,
                      icon: _pinIcon ?? BitmapDescriptor.defaultMarker,
                      anchor: const Offset(0.5, 0.92),
                    ),
                  },
                  onTap: (location) {
                    setState(() => _selectedLocation = location);
                    _updateAddress(location);
                  },
                ),
                Positioned(
                  top: 14,
                  right: 14,
                  child: Material(
                    color: scheme.surface.withValues(alpha: 0.95),
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: IconButton(
                      tooltip: 'Center on my location',
                      onPressed: _locating ? null : _recenterOnUser,
                      icon: _locating
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: accent,
                              ),
                            )
                          : Icon(
                              Icons.my_location_rounded,
                              color: scheme.onSurface,
                            ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16 + MediaQuery.of(context).viewPadding.bottom,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outline),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              color: accent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _selectedAddress,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context, _selectedLocation);
                            },
                            icon: const Icon(Icons.check_rounded, size: 19),
                            label: const Text(
                              'Confirm Location',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
