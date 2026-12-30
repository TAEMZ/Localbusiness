import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BusinessProvider extends ChangeNotifier {
  static const Duration _cacheTtl = Duration(minutes: 5);
  static const String _offlineBizCacheKey = 'cached_businesses_v1';

  static const List<String> predefinedCategories = [
    'Restaurant',
    'Hairdresser',
    'Bar',
    'Delivery',
    'Coffee',
    'Shopping',
    'Fitness',
    'Health',
    'Beauty',
    'Entertainment',
  ];

  static const List<String> addisSubCities = [
    'Bole',
    'Piassa',
    'Kazanchis',
    'Sarbet',
    'Megenagna',
    'CMC',
    'Mexico',
    'Old Airport',
    'Summit',
  ];

  static const List<String> amenityOptions = [
    'Telebirr',
    'CBE Birr',
    'POS Card',
    'Cash Only',
    'Parking',
    'Wi-Fi',
    'Backup Generator',
  ];

  static const List<String> priceTiers = [
    'Budget',
    'Mid-range',
    'Upscale',
  ];

  // Alias map so category filters match common casing/synonyms cleanly.
  static const Map<String, List<String>> _categoryAliases = {
    'restaurant': ['restaurant', 'restaurants', 'food', 'dining', 'eatery', 'migt'],
    'coffee': ['coffee', 'cafe', 'cafes', 'coffee shop', 'espresso', 'tea'],
    'hairdresser': ['hairdresser', 'hair', 'barber', 'salon', 'barbershop'],
    'bar': ['bar', 'bars', 'pub', 'lounge', 'club'],
    'delivery': ['delivery', 'courier', 'transport', 'logistics'],
    'shopping': ['shopping', 'shop', 'store', 'retail', 'mall', 'boutique', 'market'],
    'fitness': ['fitness', 'gym', 'workout', 'yoga', 'crossfit', 'sports'],
    'health': ['health', 'clinic', 'hospital', 'pharmacy', 'medical', 'dental'],
    'beauty': ['beauty', 'spa', 'skincare', 'makeup', 'nails', 'cosmetics'],
    'entertainment': ['entertainment', 'cinema', 'movie', 'gaming', 'music', 'event'],
  };

  List<Map<String, dynamic>> _businesses = [];
  Map<String, Map<String, dynamic>> _businessById = {};
  List<Map<String, dynamic>> _allReviews = [];
  Map<String, List<Map<String, dynamic>>> _reviewsByBusiness = {};
  List<Map<String, dynamic>> _offers = [];
  Set<String> _favoriteIds = {};
  Set<String> _bookmarkIds = {};
  Set<String> _followingIds = {};
  Set<String> _verifiedUserIds = {};
  List<Map<String, dynamic>> _savedLists = [];
  bool _offlineCacheHydrated = false;
  String? _loadedUserId;

  bool _isLoadingBusinesses = false;
  bool _isLoadingReviews = false;
  bool _isLoadingOffers = false;
  String? _businessesError;
  DateTime? _businessesFetchedAt;
  DateTime? _reviewsFetchedAt;
  DateTime? _offersFetchedAt;

  List<Map<String, dynamic>> get businesses => _businesses;
  List<Map<String, dynamic>> get allReviews => _allReviews;
  List<Map<String, dynamic>> get offers => _offers;
  Set<String> get favoriteIds => _favoriteIds;
  Set<String> get bookmarkIds => _bookmarkIds;
  Set<String> get followingIds => _followingIds;
  Set<String> get verifiedUserIds => _verifiedUserIds;
  List<Map<String, dynamic>> get savedLists => _savedLists;

  bool isUserVerified(String? uid) {
    if (uid == null || uid.isEmpty) return false;
    return _verifiedUserIds.contains(uid);
  }

  bool isBusinessOwnerVerified(Map<String, dynamic> business) {
    final creatorId = (business['creatorId'] ?? '').toString();
    return creatorId.isNotEmpty && _verifiedUserIds.contains(creatorId);
  }

  void markUserPhoneVerifiedLocally(String uid, String phone) {
    if (uid.isEmpty) return;
    _verifiedUserIds.add(uid);
    notifyListeners();
  }
  bool get isLoadingBusinesses => _isLoadingBusinesses;
  bool get isLoadingReviews => _isLoadingReviews;
  bool get isLoadingOffers => _isLoadingOffers;
  String? get businessesError => _businessesError;

  List<Map<String, dynamic>> get activeOffers {
    final now = DateTime.now();
    return _offers.where((o) {
      if (o['isActive'] == false) return false;
      final exp = _parseDate(o['expiresAt']);
      if (exp != null && exp.isBefore(now)) return false;
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> offersForBusiness(String businessId) =>
      activeOffers.where((o) => o['businessId']?.toString() == businessId).toList();

  List<Map<String, dynamic>> offersForOwner(String ownerUid) =>
      _offers.where((o) => o['creatorId']?.toString() == ownerUid).toList();

  Map<String, dynamic>? businessById(String id) => _businessById[id];

  bool isFavorite(String businessId) => _favoriteIds.contains(businessId);
  bool isBookmarked(String businessId) => _bookmarkIds.contains(businessId);
  bool isFollowing(String businessId) => _followingIds.contains(businessId);

  /// Engagement-ranked listings powering the editorial Trending carousel and
  /// vertical Listings swipe feed.
  List<Map<String, dynamic>> get trendingBusinesses {
    final scored = _businesses.map((b) {
      final id = (b['id'] ?? '').toString();
      final views = (b['viewCount'] as num?)?.toInt() ?? 0;
      final calls = (b['callCount'] as num?)?.toInt() ?? 0;
      final directions = (b['directionCount'] as num?)?.toInt() ?? 0;
      final reviews = reviewCountForBusiness(id);
      final avg = averageRatingForBusiness(id);
      final verifiedBonus = isBusinessOwnerVerified(b) ? 10.0 : 0.0;
      final score =
          views + (calls * 3) + (directions * 3) + (reviews * 4) + (avg * 5) + verifiedBonus;
      return (b, score);
    }).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).toList();
  }

  /// Average reviewer-reported spend (ETB) for a listing, or null if none yet.
  double? averageSpendForBusiness(String businessId) {
    final spends = reviewsForBusiness(businessId)
        .map((r) => (r['approxSpend'] as num?)?.toDouble())
        .where((v) => v != null && v > 0)
        .cast<double>()
        .toList();
    if (spends.isEmpty) return null;
    return spends.reduce((a, b) => a + b) / spends.length;
  }

  /// Average rating across all listings in the same category (Addis benchmark).
  double categoryAverageRating(String category) {
    final target = category.trim().toLowerCase();
    var sum = 0.0;
    var count = 0;
    for (final b in _businesses) {
      final cat = (b['category'] ?? '').toString().trim().toLowerCase();
      if (cat != target) continue;
      for (final r in reviewsForBusiness(b['id'].toString())) {
        final v = (r['rating'] as num?)?.toDouble() ?? 0.0;
        if (v > 0) {
          sum += v;
          count++;
        }
      }
    }
    return count > 0 ? sum / count : 0.0;
  }

  /// Detects nearby listings (< 150m) with a similar name when creating a listing.
  List<Map<String, dynamic>> findPotentialDuplicates({
    required String name,
    required double lat,
    required double lng,
    String? excludeId,
  }) {
    final needle = name.trim().toLowerCase();
    if (needle.length < 3) return const [];
    final hits = <Map<String, dynamic>>[];
    for (final b in _businesses) {
      if (excludeId != null && b['id']?.toString() == excludeId) continue;
      final otherName = (b['name'] ?? '').toString().trim().toLowerCase();
      final loc = b['location'] as Map<String, dynamic>?;
      final oLat = (loc?['latitude'] as num?)?.toDouble();
      final oLng = (loc?['longitude'] as num?)?.toDouble();
      if (oLat == null || oLng == null) continue;
      final dist = Geolocator.distanceBetween(lat, lng, oLat, oLng);
      final nameOverlap = otherName.contains(needle) ||
          needle.contains(otherName) ||
          (otherName.split(' ').first == needle.split(' ').first &&
              needle.split(' ').first.length >= 4);
      if (dist <= 150 && nameOverlap) {
        hits.add({...b, 'distance': dist});
      }
    }
    return hits;
  }

  List<Map<String, dynamic>> reviewsForBusiness(String businessId) =>
      _reviewsByBusiness[businessId] ?? const [];

  double averageRatingForBusiness(String businessId) {
    final list = reviewsForBusiness(businessId);
    if (list.isEmpty) return 0.0;
    var sum = 0.0;
    for (final r in list) {
      sum += (r['rating'] as num?)?.toDouble() ?? 0.0;
    }
    return sum / list.length;
  }

  int reviewCountForBusiness(String businessId) =>
      reviewsForBusiness(businessId).length;

  /// Returns the given user's existing review for a business, or null if none.
  Map<String, dynamic>? userReviewForBusiness(
    String businessId,
    String? userId,
  ) {
    if (userId == null || userId.isEmpty) return null;
    for (final r in reviewsForBusiness(businessId)) {
      if (r['userId']?.toString() == userId) return r;
    }
    return null;
  }

  List<Map<String, dynamic>> businessesForOwner(String ownerUid) =>
      _businesses.where((b) => b['creatorId'] == ownerUid).toList();

  List<Map<String, dynamic>> get favoriteBusinesses =>
      _businesses.where((b) => _favoriteIds.contains(b['id'])).toList();

  List<Map<String, dynamic>> get bookmarkedBusinesses =>
      _businesses.where((b) => _bookmarkIds.contains(b['id'])).toList();

  bool _isCacheFresh(DateTime? fetchedAt) {
    if (fetchedAt == null) return false;
    return DateTime.now().difference(fetchedAt) < _cacheTtl;
  }

  Future<void> _restoreOfflineCache() async {
    if (_offlineCacheHydrated) return;
    _offlineCacheHydrated = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_offlineBizCacheKey);
      if (raw == null || raw.isEmpty || _businesses.isNotEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final list = decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (list.isEmpty) return;
      _businesses = list;
      _businessById = {
        for (final b in list)
          if (b['id'] != null) b['id'].toString(): b,
      };
      notifyListeners();
    } catch (e) {
      debugPrint('Offline cache restore skipped: $e');
    }
  }

  dynamic _jsonSafe(dynamic v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is DateTime) return v.toIso8601String();
    if (v is GeoPoint) {
      return {'latitude': v.latitude, 'longitude': v.longitude};
    }
    if (v is List) return v.map(_jsonSafe).toList();
    if (v is Map) {
      return v.map((k, val) => MapEntry(k.toString(), _jsonSafe(val)));
    }
    return v;
  }

  Future<void> _persistOfflineCache(List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map(_jsonSafe).toList());
      await prefs.setString(_offlineBizCacheKey, encoded);
    } catch (e) {
      debugPrint('Offline cache write skipped: $e');
    }
  }

  Future<void> ensureLoaded({bool forceRefresh = false}) async {
    await _restoreOfflineCache();
    await Future.wait([
      fetchBusinesses(forceRefresh: forceRefresh),
      fetchReviews(forceRefresh: forceRefresh),
      fetchOffers(forceRefresh: forceRefresh),
      fetchUserSaved(forceRefresh: forceRefresh),
      fetchVerifiedUsers(),
    ]);
  }

  Future<void> fetchVerifiedUsers() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .where('phoneVerified', isEqualTo: true)
          .get();
      _verifiedUserIds = snap.docs.map((d) => d.id).toSet();
      notifyListeners();
    } catch (e) {
      debugPrint('BusinessProvider.fetchVerifiedUsers error: $e');
    }
  }

  Future<void> fetchOffers({bool forceRefresh = false}) async {
    if (!forceRefresh && _offers.isNotEmpty && _isCacheFresh(_offersFetchedAt)) {
      return;
    }
    if (_isLoadingOffers && !forceRefresh) return;
    _isLoadingOffers = true;
    notifyListeners();
    try {
      final snap = await FirebaseFirestore.instance.collection('offers').get();
      final list = snap.docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .toList()
        ..sort((a, b) {
          final ta = _parseDate(a['createdAt']);
          final tb = _parseDate(b['createdAt']);
          if (ta == null && tb == null) return 0;
          if (ta == null) return 1;
          if (tb == null) return -1;
          return tb.compareTo(ta);
        });
      _offers = list;
      _offersFetchedAt = DateTime.now();
    } catch (e) {
      debugPrint('BusinessProvider.fetchOffers error: $e');
    } finally {
      _isLoadingOffers = false;
      notifyListeners();
    }
  }

  Future<void> fetchBusinesses({bool forceRefresh = false}) async {
    if (!forceRefresh && _businesses.isNotEmpty && _isCacheFresh(_businessesFetchedAt)) {
      return;
    }
    if (_isLoadingBusinesses && !forceRefresh) return;

    _isLoadingBusinesses = true;
    _businessesError = null;
    notifyListeners();

    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('businesses').get();
      final list = snapshot.docs
          .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
          .toList();

      _businesses = list;
      _businessById = {for (final b in list) b['id'] as String: b};
      _businessesFetchedAt = DateTime.now();
      _persistOfflineCache(list);
    } catch (e) {
      debugPrint('BusinessProvider.fetchBusinesses error: $e');
      if (_businesses.isEmpty) {
        _businessesError = 'Unable to load businesses right now.';
      }
    } finally {
      _isLoadingBusinesses = false;
      notifyListeners();
    }
  }

  Future<void> fetchReviews({bool forceRefresh = false}) async {
    if (!forceRefresh && _allReviews.isNotEmpty && _isCacheFresh(_reviewsFetchedAt)) {
      return;
    }
    if (_isLoadingReviews && !forceRefresh) return;

    _isLoadingReviews = true;
    notifyListeners();

    try {
      List<Map<String, dynamic>> loaded = [];
      try {
        final snapshot = await FirebaseFirestore.instance
            .collectionGroup('reviews')
            .get();
        loaded = snapshot.docs.map((doc) {
          final data = doc.data();
          return <String, dynamic>{
            'id': doc.id,
            'reviewId': doc.id,
            'userId': doc.reference.parent.parent?.id,
            ...data,
          };
        }).toList();
      } catch (e) {
        // Safe fallback if collectionGroup index/rules fail.
        debugPrint('collectionGroup reviews fallback: $e');
        final users = await FirebaseFirestore.instance.collection('users').get();
        for (final userDoc in users.docs) {
          final sub = await userDoc.reference.collection('reviews').get();
          for (final doc in sub.docs) {
            loaded.add({
              'id': doc.id,
              'reviewId': doc.id,
              'userId': userDoc.id,
              ...doc.data(),
            });
          }
        }
      }

      // Attach business metadata & sort newest first
      final grouped = <String, List<Map<String, dynamic>>>{};
      final enriched = <Map<String, dynamic>>[];

      for (final r in loaded) {
        final businessId = r['business_id']?.toString() ?? '';
        if (businessId.isEmpty) continue;
        final business = _businessById[businessId];
        final enrichedReview = <String, dynamic>{
          ...r,
          'businessName': business?['name'] ?? r['businessName'] ?? 'Business',
          'businessCategory': business?['category'] ?? 'General',
        };
        enriched.add(enrichedReview);
        grouped.putIfAbsent(businessId, () => []).add(enrichedReview);
      }

      int compareCreatedAt(Map<String, dynamic> a, Map<String, dynamic> b) {
        final ta = _parseDate(a['created_at']);
        final tb = _parseDate(b['created_at']);
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      }

      enriched.sort(compareCreatedAt);
      for (final list in grouped.values) {
        list.sort(compareCreatedAt);
      }

      _allReviews = enriched;
      _reviewsByBusiness = grouped;
      _reviewsFetchedAt = DateTime.now();
    } catch (e) {
      debugPrint('BusinessProvider.fetchReviews error: $e');
    } finally {
      _isLoadingReviews = false;
      notifyListeners();
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> fetchUserSaved({bool forceRefresh = false}) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      _loadedUserId = null;
      _favoriteIds = {};
      _bookmarkIds = {};
      _followingIds = {};
      _savedLists = [];
      notifyListeners();
      return;
    }
    if (!forceRefresh && _loadedUserId == userId) return;

    try {
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(userId);
      final results = await Future.wait([
        userRef.collection('favorites').get(),
        userRef.collection('bookmarks').get(),
        userRef.collection('following').get(),
        userRef.collection('savedLists').get(),
      ]);
      _favoriteIds = results[0].docs.map((d) => d.id).toSet();
      _bookmarkIds = results[1].docs.map((d) => d.id).toSet();
      _followingIds = results[2].docs.map((d) => d.id).toSet();
      _savedLists = results[3]
          .docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .toList()
        ..sort((a, b) =>
            (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));
      _loadedUserId = userId;
      notifyListeners();
    } catch (e) {
      debugPrint('BusinessProvider.fetchUserSaved error: $e');
    }
  }

  Future<bool> createSavedList(String name, {String? initialBusinessId}) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final clean = name.trim();
    if (userId == null || clean.isEmpty) return false;
    try {
      final payload = <String, dynamic>{
        'name': clean,
        'businessIds': initialBusinessId != null ? [initialBusinessId] : <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      };
      final ref = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('savedLists')
          .add(payload);
      _savedLists = [
        ..._savedLists,
        {
          'id': ref.id,
          'name': clean,
          'businessIds':
              initialBusinessId != null ? [initialBusinessId] : <String>[],
        },
      ];
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('createSavedList failed: $e');
      return false;
    }
  }

  Future<bool> deleteSavedList(String listId) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || listId.isEmpty) return false;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('savedLists')
          .doc(listId)
          .delete();
      _savedLists = _savedLists.where((l) => l['id'] != listId).toList();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('deleteSavedList failed: $e');
      return false;
    }
  }

  Future<bool> toggleBusinessInList(String listId, String businessId) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return false;
    final idx = _savedLists.indexWhere((l) => l['id'] == listId);
    if (idx < 0) return false;

    final current = List<String>.from(
      ((_savedLists[idx]['businessIds'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString()),
    );
    final wasIn = current.contains(businessId);
    if (wasIn) {
      current.remove(businessId);
    } else {
      current.add(businessId);
    }
    _savedLists[idx] = {..._savedLists[idx], 'businessIds': current};
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('savedLists')
          .doc(listId)
          .update({
        'businessIds': wasIn
            ? FieldValue.arrayRemove([businessId])
            : FieldValue.arrayUnion([businessId]),
      });
      return true;
    } catch (e) {
      debugPrint('toggleBusinessInList failed: $e');
      await fetchUserSaved(forceRefresh: true);
      return false;
    }
  }

  bool isReviewHelpful(Map<String, dynamic> review, String? uid) {
    if (uid == null || uid.isEmpty) return false;
    final list = (review['helpfulBy'] as List<dynamic>?) ?? const [];
    return list.any((e) => e.toString() == uid);
  }

  int reviewHelpfulCount(Map<String, dynamic> review) {
    final list = (review['helpfulBy'] as List<dynamic>?) ?? const [];
    return list.length;
  }

  Future<bool> toggleReviewHelpful(Map<String, dynamic> review) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final reviewerUid = (review['userId'] ?? '').toString();
    final reviewId = (review['reviewId'] ?? review['id'] ?? '').toString();
    if (uid == null || reviewerUid.isEmpty || reviewId.isEmpty) return false;

    final wasHelpful = isReviewHelpful(review, uid);
    final nextList = List<String>.from(
      ((review['helpfulBy'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString()),
    );
    if (wasHelpful) {
      nextList.remove(uid);
    } else if (!nextList.contains(uid)) {
      nextList.add(uid);
    }

    // Optimistic local update
    review['helpfulBy'] = nextList;
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(reviewerUid)
          .collection('reviews')
          .doc(reviewId)
          .update({
        'helpfulBy': wasHelpful
            ? FieldValue.arrayRemove([uid])
            : FieldValue.arrayUnion([uid]),
      });
      return true;
    } catch (e) {
      debugPrint('toggleReviewHelpful failed: $e');
      await fetchReviews(forceRefresh: true);
      return false;
    }
  }

  Future<bool> pinReviewForBusiness(String businessId, String? reviewId) async {
    try {
      await FirebaseFirestore.instance
          .collection('businesses')
          .doc(businessId)
          .update({
        'pinnedReviewId':
            reviewId == null || reviewId.isEmpty ? FieldValue.delete() : reviewId,
      });
      final existing = _businessById[businessId];
      if (existing != null) {
        final next = Map<String, dynamic>.from(existing);
        if (reviewId == null || reviewId.isEmpty) {
          next.remove('pinnedReviewId');
        } else {
          next['pinnedReviewId'] = reviewId;
        }
        upsertBusinessLocally(next);
      }
      return true;
    } catch (e) {
      debugPrint('pinReviewForBusiness failed: $e');
      return false;
    }
  }

  Future<bool> updateQuickStatus({
    required String businessId,
    required bool temporarilyClosed,
    required bool fastingMenu,
    required String holidayHoursNote,
  }) async {
    try {
      final cleanNote = holidayHoursNote.trim();
      await FirebaseFirestore.instance
          .collection('businesses')
          .doc(businessId)
          .update({
        'temporarilyClosed': temporarilyClosed,
        'fastingMenu': fastingMenu,
        'holidayHoursNote': cleanNote,
      });
      final existing = _businessById[businessId];
      if (existing != null) {
        upsertBusinessLocally({
          ...existing,
          'temporarilyClosed': temporarilyClosed,
          'fastingMenu': fastingMenu,
          'holidayHoursNote': cleanNote,
        });
      }
      return true;
    } catch (e) {
      debugPrint('updateQuickStatus failed: $e');
      return false;
    }
  }

  List<Map<String, dynamic>> sortByDistance(
    List<Map<String, dynamic>> list,
    Position? userPos,
  ) {
    if (userPos == null) return list;
    final copy = [...list];
    copy.sort((a, b) {
      double dist(Map<String, dynamic> biz) {
        final loc = biz['location'];
        if (loc is! Map) return double.infinity;
        final lat = (loc['latitude'] as num?)?.toDouble();
        final lng = (loc['longitude'] as num?)?.toDouble();
        if (lat == null || lng == null) return double.infinity;
        return Geolocator.distanceBetween(
          userPos.latitude,
          userPos.longitude,
          lat,
          lng,
        );
      }

      return dist(a).compareTo(dist(b));
    });
    return copy;
  }

  Future<bool> toggleFollow(String businessId, String businessName) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || businessId.isEmpty) return false;

    final wasFollowing = _followingIds.contains(businessId);
    if (wasFollowing) {
      _followingIds.remove(businessId);
    } else {
      _followingIds.add(businessId);
    }
    notifyListeners();

    try {
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('following')
          .doc(businessId);
      if (wasFollowing) {
        await ref.delete();
      } else {
        await ref.set({
          'businessId': businessId,
          'businessName': businessName,
          'followedAt': FieldValue.serverTimestamp(),
        });
      }
      await NotificationService.toggleBusinessTopic(businessId, !wasFollowing);
      return true;
    } catch (e) {
      debugPrint('toggleFollow failed: $e');
      if (wasFollowing) {
        _followingIds.add(businessId);
      } else {
        _followingIds.remove(businessId);
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleFavorite(Map<String, dynamic> businessData) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return false;
    final id = (businessData['id'] ?? '').toString();
    if (id.isEmpty) return false;

    final wasSaved = _favoriteIds.contains(id);
    if (wasSaved) {
      _favoriteIds.remove(id);
    } else {
      _favoriteIds.add(id);
    }
    notifyListeners();

    try {
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('favorites')
          .doc(id);
      if (wasSaved) {
        await ref.delete();
      } else {
        await ref.set(businessData);
      }
      return true;
    } catch (e) {
      debugPrint('toggleFavorite failed: $e');
      if (wasSaved) {
        _favoriteIds.add(id);
      } else {
        _favoriteIds.remove(id);
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleBookmark(Map<String, dynamic> businessData) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return false;
    final id = (businessData['id'] ?? '').toString();
    if (id.isEmpty) return false;

    final wasSaved = _bookmarkIds.contains(id);
    if (wasSaved) {
      _bookmarkIds.remove(id);
    } else {
      _bookmarkIds.add(id);
    }
    notifyListeners();

    try {
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('bookmarks')
          .doc(id);
      if (wasSaved) {
        await ref.delete();
      } else {
        await ref.set(businessData);
      }
      return true;
    } catch (e) {
      debugPrint('toggleBookmark failed: $e');
      if (wasSaved) {
        _bookmarkIds.add(id);
      } else {
        _bookmarkIds.remove(id);
      }
      notifyListeners();
      return false;
    }
  }

  /// Checks whether a business matches a category filter (case-insensitive + aliases).
  bool matchesCategory(
    Map<String, dynamic> business,
    String targetCategory, {
    bool isCustomCategory = false,
  }) {
    final raw = (business['category'] ?? '').toString().trim().toLowerCase();
    if (raw.isEmpty) return false;

    if (isCustomCategory || targetCategory.toLowerCase() == 'other') {
      final allKnownAliases = _categoryAliases.values.expand((v) => v).toSet();
      final matchesKnown = allKnownAliases.any(
        (alias) => raw == alias || raw.contains(alias),
      );
      return !matchesKnown;
    }

    final key = targetCategory.trim().toLowerCase();
    final aliases = _categoryAliases[key] ?? [key];
    return aliases.any((alias) => raw == alias || raw.contains(alias));
  }

  bool matchesArea(Map<String, dynamic> business, String area) {
    final target = area.trim().toLowerCase();
    if (target.isEmpty || target == 'all areas') return true;
    final haystack = [
      business['city'],
      business['locationName'],
      business['address'],
      business['name'],
      business['description'],
    ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
    return haystack.contains(target);
  }

  List<Map<String, dynamic>> filterByCategory(
    String category, {
    bool isCustomCategory = false,
    Position? userPosition,
    double? maxDistanceMeters,
    String? area,
    bool openNowOnly = false,
    Set<String> requiredAmenities = const {},
    String? priceTier,
  }) {
    final results = <Map<String, dynamic>>[];
    for (final b in _businesses) {
      if (!matchesCategory(b, category, isCustomCategory: isCustomCategory)) {
        continue;
      }
      if (area != null && area.isNotEmpty && !matchesArea(b, area)) {
        continue;
      }
      if (openNowOnly) {
        final status = BusinessHours.evaluate(b);
        if (!status.isKnown || !status.isOpen) continue;
      }
      if (priceTier != null && priceTier.isNotEmpty) {
        final tier = (b['priceTier'] ?? '').toString().trim().toLowerCase();
        if (tier != priceTier.trim().toLowerCase()) continue;
      }
      if (requiredAmenities.isNotEmpty) {
        final bizAmenities = ((b['amenities'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString().toLowerCase())
            .toSet();
        final matchesAll = requiredAmenities
            .every((a) => bizAmenities.contains(a.toLowerCase()));
        if (!matchesAll) continue;
      }

      double? distance;
      final loc = b['location'] as Map<String, dynamic>?;
      if (userPosition != null && loc != null) {
        final lat = (loc['latitude'] as num?)?.toDouble();
        final lng = (loc['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          distance = Geolocator.distanceBetween(
            userPosition.latitude,
            userPosition.longitude,
            lat,
            lng,
          );
          if (maxDistanceMeters != null && distance > maxDistanceMeters) {
            continue;
          }
        }
      }

      results.add({
        ...b,
        if (distance != null) 'distance': distance,
      });
    }

    if (userPosition != null) {
      results.sort((a, b) {
        final da = (a['distance'] as num?)?.toDouble() ?? double.infinity;
        final db = (b['distance'] as num?)?.toDouble() ?? double.infinity;
        return da.compareTo(db);
      });
    }
    return results;
  }

  List<Map<String, dynamic>> searchLocal(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return _businesses;
    return _businesses.where((b) {
      final name = (b['name'] ?? '').toString().toLowerCase();
      final category = (b['category'] ?? '').toString().toLowerCase();
      final city = (b['city'] ?? '').toString().toLowerCase();
      final desc = (b['description'] ?? '').toString().toLowerCase();
      return name.contains(q) ||
          category.contains(q) ||
          city.contains(q) ||
          desc.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> nearbyBusinesses(
    Position userPosition, {
    double maxMeters = 5000,
  }) {
    final items = <Map<String, dynamic>>[];
    for (final b in _businesses) {
      final loc = b['location'] as Map<String, dynamic>?;
      if (loc == null) continue;
      final lat = (loc['latitude'] as num?)?.toDouble();
      final lng = (loc['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final distance = Geolocator.distanceBetween(
        userPosition.latitude,
        userPosition.longitude,
        lat,
        lng,
      );
      if (distance <= maxMeters) {
        items.add({...b, 'distance': distance});
      }
    }
    items.sort(
      (a, b) => (a['distance'] as double).compareTo(b['distance'] as double),
    );
    return items;
  }

  void invalidateBusinesses() {
    _businessesFetchedAt = null;
    fetchBusinesses(forceRefresh: true);
  }

  void invalidateReviews() {
    _reviewsFetchedAt = null;
    fetchReviews(forceRefresh: true);
  }

  void invalidateOffers() {
    _offersFetchedAt = null;
    fetchOffers(forceRefresh: true);
  }

  void clearSessionData() {
    _loadedUserId = null;
    _favoriteIds = {};
    _bookmarkIds = {};
    _followingIds = {};
    _savedLists = [];
    notifyListeners();
  }

  void removeBusinessLocally(String businessId) {
    _businesses.removeWhere((b) => b['id'] == businessId);
    _businessById.remove(businessId);
    _reviewsByBusiness.remove(businessId);
    _allReviews.removeWhere((r) => r['business_id'] == businessId);
    _favoriteIds.remove(businessId);
    _bookmarkIds.remove(businessId);
    notifyListeners();
  }

  void upsertBusinessLocally(Map<String, dynamic> business) {
    final id = business['id']?.toString();
    if (id == null || id.isEmpty) return;
    _businessById[id] = business;
    final idx = _businesses.indexWhere((b) => b['id'] == id);
    if (idx >= 0) {
      _businesses[idx] = business;
    } else {
      _businesses.insert(0, business);
    }
    _businessesFetchedAt = DateTime.now();
    notifyListeners();
  }
}
