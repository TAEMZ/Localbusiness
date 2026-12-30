import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Fire-and-forget engagement counter tracking for business owners.
/// Views are deduplicated per app session so widget rebuilds never double count.
class AnalyticsTracker {
  AnalyticsTracker._();

  static final _firestore = FirebaseFirestore.instance;
  static final Set<String> _viewedThisSession = <String>{};

  static Future<void> trackView(String businessId) async {
    if (businessId.isEmpty || _viewedThisSession.contains(businessId)) return;
    _viewedThisSession.add(businessId);
    await _incrementField(businessId, 'viewCount');
  }

  static Future<void> trackCallTap(String businessId) async {
    if (businessId.isEmpty) return;
    await _incrementField(businessId, 'callCount');
  }

  static Future<void> trackDirectionTap(String businessId) async {
    if (businessId.isEmpty) return;
    await _incrementField(businessId, 'directionCount');
  }

  static Future<void> _incrementField(String businessId, String field) async {
    try {
      await _firestore.collection('businesses').doc(businessId).update({
        field: FieldValue.increment(1),
      });
    } catch (e) {
      debugPrint('AnalyticsTracker.$field failed for $businessId: $e');
    }
  }
}
