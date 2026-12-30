import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/services/analytics_tracker.dart';
import 'package:localbusiness/services/moderation_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/auth/auth_modal.dart';
import 'package:localbusiness/views/user/call_action.dart';
import 'package:localbusiness/views/user/email_action.dart';
import 'package:localbusiness/views/user/location_utils.dart';
import 'package:localbusiness/views/user/sharing_service.dart';
import 'package:localbusiness/widgets/reviews_dialog.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';

class NearDetailsPage extends StatefulWidget {
  final Map<String, dynamic> businessData;
  final String businessId;
  final String creatorId;

  const NearDetailsPage({
    super.key,
    required this.businessData,
    required this.businessId,
    required this.creatorId,
  });

  @override
  State<NearDetailsPage> createState() => _NearDetailsPageState();
}

class _NearDetailsPageState extends State<NearDetailsPage> {
  LatLng? _userPosition;
  LatLng? _businessPosition;
  bool _isLoading = false;
  String _locationText = 'Location unavailable';
  int _currentImageIndex = 0;
  bool _reportedLocally = false;

  @override
  void initState() {
    super.initState();
    final location = widget.businessData['location'] as Map<String, dynamic>?;
    final lat = (location?['latitude'] as num?)?.toDouble();
    final lng = (location?['longitude'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      _businessPosition = LatLng(lat, lng);
      _loadLocationName();
    }
    _getUserLocation();
    AnalyticsTracker.trackView(widget.businessId);
  }

  Future<void> _getUserLocation() async {
    setState(() => _isLoading = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() => _userPosition = LatLng(position.latitude, position.longitude));
    } catch (e) {
      debugPrint('Error fetching user location: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadLocationName() async {
    if (_businessPosition == null) return;
    final name = await LocationUtils.getLocationName(
      _businessPosition!.latitude,
      _businessPosition!.longitude,
    );
    if (!mounted) return;
    setState(() => _locationText = name);
  }

  void _navigateToMap() {
    if (_businessPosition == null || _userPosition == null) {
      Sonner.warning(
        context,
        'Location unavailable',
        description: 'Your GPS coordinates are still loading.',
      );
      return;
    }
    AnalyticsTracker.trackDirectionTap(widget.businessId);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MapPage(
          userPosition: _userPosition!,
          businessPosition: _businessPosition!,
          businessName: (widget.businessData['name'] ?? 'Directions').toString(),
        ),
      ),
    );
  }

  void _showAuthModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AuthModal(role: 'user', isBottomSheet: true),
    );
  }

  bool _isAlreadyReported() {
    if (_reportedLocally) return true;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    final reporters = (widget.businessData['flaggedBy'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        <String>{};
    return reporters.contains(uid);
  }

  Future<void> _flagBusiness() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showAuthModal();
      return;
    }
    if (_isAlreadyReported()) {
      Sonner.info(
        context,
        'Already reported',
        description: 'This listing is already queued for moderation review.',
      );
      return;
    }
    final localization = AppLocalizations.of(context)!;
    final confirmed = await Sonner.confirm(
      context,
      title: localization.flag_business,
      message: localization.flag_business_confirmation,
      confirmLabel: localization.flag,
      cancelLabel: localization.cancel,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final bizName = (widget.businessData['name'] ?? 'Listing').toString();
    try {
      final autoSuspended = await ModerationService.reportBusiness(
        businessId: widget.businessId,
        businessName: bizName,
        creatorId: widget.creatorId,
      );
      if (!mounted) return;
      setState(() => _reportedLocally = true);
      Sonner.success(
        context,
        'Listing reported',
        description: autoSuspended
            ? 'Account reached threshold and was suspended pending review.'
            : 'Administrators have been notified.',
      );
    } catch (e) {
      if (!mounted) return;
      Sonner.error(
        context,
        'Unable to report listing',
        description: e.toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final isGuest = FirebaseAuth.instance.currentUser == null;
    final data = widget.businessData;
    final imageUrls = (data['images'] as List<dynamic>?)?.cast<String>() ?? [];
    final name = (data['name'] ?? 'Business Details').toString();
    final phone = (data['phone'] ?? '').toString();
    final email = (data['email'] ?? '').toString();
    final category = (data['category'] ?? 'General').toString();
    final description = (data['description'] ?? 'No description available.').toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
        actions: [
          IconButton(
            tooltip: _isAlreadyReported() ? 'Reported' : localization.flag,
            icon: Icon(
              _isAlreadyReported()
                  ? Icons.flag_rounded
                  : Icons.outlined_flag_rounded,
              color: _isAlreadyReported()
                  ? scheme.onSurfaceVariant.withValues(alpha: 0.55)
                  : scheme.onSurfaceVariant,
            ),
            onPressed: _flagBusiness,
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          0,
          0,
          0,
          32 + MediaQuery.of(context).viewPadding.bottom,
        ),
        children: [
          SizedBox(
            height: 240,
            child: imageUrls.isNotEmpty
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        itemCount: imageUrls.length,
                        onPageChanged: (i) =>
                            setState(() => _currentImageIndex = i),
                        itemBuilder: (_, i) => SmartImage(
                          url: imageUrls[i],
                          category: category,
                          fit: BoxFit.cover,
                        ),
                      ),
                      if (imageUrls.length > 1)
                        Positioned(
                          bottom: 12,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              imageUrls.length,
                              (i) => AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: _currentImageIndex == i ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(99),
                                  color: _currentImageIndex == i
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.5),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  )
                : Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.storefront_outlined,
                      size: 56,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Text(
                      category.toUpperCase(),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.accentOf(context),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  name,
                  style: AppTypography.display(context, size: 26),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _locationText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Directions CTA
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _navigateToMap,
                    icon: const Icon(Icons.directions_outlined, size: 20),
                    label: Text(
                      _isLoading
                          ? localization.fetching_Directions
                          : localization.get_directions,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Action Row
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: isGuest
                            ? _showAuthModal
                            : () {
                                AnalyticsTracker.trackCallTap(
                                  widget.businessId,
                                );
                                CallAction.launchCaller(phone);
                              },
                        child: const Icon(Icons.call_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: isGuest
                            ? _showAuthModal
                            : () => EmailAction.launchEmail(
                                  toEmail: email,
                                  subject: 'Regarding $name',
                                  body: 'Hello, I would like to inquire...',
                                ),
                        child: const Icon(Icons.mail_outline_rounded, size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: isGuest
                            ? _showAuthModal
                            : () => ShareService.shareBusiness(
                                  name: name,
                                  description: description,
                                  phone: phone,
                                  category: category,
                                  context: context,
                                ),
                        child: const Icon(Icons.share_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: isGuest
                            ? _showAuthModal
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ReviewPage(businessId: widget.businessId),
                                  ),
                                ),
                        child: const Icon(Icons.rate_review_outlined, size: 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  localization.about,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      description,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  'Information',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _DetailLine(
                        icon: Icons.person_outline_rounded,
                        label: localization.owners_name,
                        value: (data['owner_name'] ?? 'N/A').toString(),
                      ),
                      const Divider(indent: 52),
                      _DetailLine(
                        icon: Icons.schedule_rounded,
                        label: 'Hours',
                        value:
                            '${data['opening_hours'] ?? 'N/A'} – ${data['closing_hours'] ?? 'N/A'}',
                      ),
                      const Divider(indent: 52),
                      _DetailLine(
                        icon: Icons.calendar_today_outlined,
                        label: localization.operating_days,
                        value: (data['operating_days'] ?? 'N/A').toString(),
                      ),
                      const Divider(indent: 52),
                      _DetailLine(
                        icon: Icons.payments_outlined,
                        label: localization.prince_range,
                        value: (data['price_range'] ?? 'N/A').toString(),
                      ),
                      const Divider(indent: 52),
                      _DetailLine(
                        icon: Icons.phone_outlined,
                        label: localization.phone,
                        value: phone.isNotEmpty ? phone : 'N/A',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPage extends StatelessWidget {
  final LatLng userPosition;
  final LatLng businessPosition;
  final String businessName;

  const _MapPage({
    required this.userPosition,
    required this.businessPosition,
    required this.businessName,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(businessName),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: userPosition,
          zoom: 13,
        ),
        markers: {
          Marker(
            markerId: const MarkerId('user'),
            position: userPosition,
            infoWindow: const InfoWindow(title: 'Your Location'),
          ),
          Marker(
            markerId: const MarkerId('business'),
            position: businessPosition,
            infoWindow: InfoWindow(title: businessName),
          ),
        },
        polylines: {
          Polyline(
            polylineId: const PolylineId('route'),
            color: scheme.primary,
            width: 4,
            points: [userPosition, businessPosition],
          ),
        },
      ),
    );
  }
}
