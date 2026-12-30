import 'package:geolocator/geolocator.dart';
import 'package:localbusiness/l10n/app_localizations.dart';

/// Computes straight-line distance and practical Addis Ababa travel-time estimates.
class DistanceUtils {
  DistanceUtils._();

  static double? distanceMetersTo(
    Position? userPos,
    Map<String, dynamic> business,
  ) {
    if (userPos == null) return null;
    final loc = business['location'];
    if (loc is! Map) return null;
    final lat = (loc['latitude'] as num?)?.toDouble();
    final lng = (loc['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return Geolocator.distanceBetween(
      userPos.latitude,
      userPos.longitude,
      lat,
      lng,
    );
  }

  static String formatDistance(double meters, AppLocalizations l) {
    if (meters < 1000) {
      return l.m_away(meters.round().toString());
    }
    return l.km_away((meters / 1000).toStringAsFixed(1));
  }

  /// Walking estimate (80 m/min) for short distances up to 1.5 km,
  /// driving estimate (400 m/min ~24 km/h Addis urban average) beyond that.
  static String formatTravelTime(double meters, AppLocalizations l) {
    if (meters <= 1500) {
      final mins = (meters / 80).ceil().clamp(1, 30);
      return l.min_walk(mins.toString());
    }
    final mins = (meters / 400).ceil().clamp(3, 180);
    return l.min_drive(mins.toString());
  }

  static String compactLabel(double meters, AppLocalizations l) {
    final dist = meters < 1000
        ? '${meters.round()} m'
        : '${(meters / 1000).toStringAsFixed(1)} km';
    final eta = formatTravelTime(meters, l);
    return '$dist · $eta';
  }
}
