import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class LocationProvider with ChangeNotifier {
  Position? _currentPosition;
  String? _errorMessage;
  bool _isLoading = false;

  Position? get currentPosition => _currentPosition;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;

  /// Non-throwing startup helper so disabled GPS never triggers an unhandled exception.
  Future<Position?> tryFetchLocation() async {
    try {
      return await getLocation();
    } catch (e) {
      debugPrint('Location unavailable: $e');
      return null;
    }
  }

  Future<Position> getLocation() async {
    if (_currentPosition != null) {
      return _currentPosition!;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _errorMessage = 'Location services are disabled.';
        throw Exception(_errorMessage);
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _errorMessage = 'Location permission denied.';
        throw Exception(_errorMessage);
      }

      _currentPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      return _currentPosition!;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
