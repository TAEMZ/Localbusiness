import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:localbusiness/services/notification_service.dart';

/// Shared reporting & automatic-moderation service.
/// Automatically suspends non-admin accounts once `totalFlagsReceived` reaches
/// [autoSuspendFlagThreshold], while still notifying admins on every report.
class ModerationService {
  ModerationService._();

  static const int autoSuspendFlagThreshold = 5;
  static final _firestore = FirebaseFirestore.instance;

  static bool isReportedByUser(Map<String, dynamic> data, String? uid) {
    if (uid == null || uid.isEmpty) return false;
    final reporters = (data['flaggedBy'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        const <String>{};
    return reporters.contains(uid);
  }

  /// Records a listing report, updates the owner's flag count atomically,
  /// auto-suspends non-admin owners at [autoSuspendFlagThreshold], and notifies admins.
  static Future<bool> reportBusiness({
    required String businessId,
    required String businessName,
    required String creatorId,
  }) async {
    final reporter = FirebaseAuth.instance.currentUser;
    if (reporter == null) return false;

    await _firestore.collection('businesses').doc(businessId).update({
      'flags': FieldValue.increment(1),
      'flaggedAt': FieldValue.serverTimestamp(),
      'flaggedBy': FieldValue.arrayUnion([reporter.uid]),
    });

    final autoSuspended = await _incrementAndMaybeSuspend(creatorId);

    await NotificationService.notifyAdmins(
      type: autoSuspended ? 'auto_suspend' : 'flag_listing',
      title: autoSuspended
          ? 'Account auto-suspended ($autoSuspendFlagThreshold+ flags)'
          : 'Listing reported',
      body: autoSuspended
          ? 'Owner of "$businessName" reached $autoSuspendFlagThreshold+ flags and was automatically suspended.'
          : '"$businessName" was flagged for moderation review.',
      businessId: businessId,
      targetId: creatorId,
    );

    return autoSuspended;
  }

  /// Records a review report, updates the reviewer's flag count atomically,
  /// auto-suspends non-admin reviewers at [autoSuspendFlagThreshold], and notifies admins.
  static Future<bool> reportReview({
    required String reviewId,
    required String reviewerUid,
    required String reviewerName,
    required String businessId,
    required String businessName,
  }) async {
    final reporter = FirebaseAuth.instance.currentUser;
    if (reporter == null) return false;

    await _firestore
        .collection('users')
        .doc(reviewerUid)
        .collection('reviews')
        .doc(reviewId)
        .update({
      'flags': FieldValue.increment(1),
      'flaggedAt': FieldValue.serverTimestamp(),
      'flaggedBy': FieldValue.arrayUnion([reporter.uid]),
    });

    final autoSuspended = await _incrementAndMaybeSuspend(reviewerUid);

    await NotificationService.notifyAdmins(
      type: autoSuspended ? 'auto_suspend' : 'flag_review',
      title: autoSuspended
          ? 'Account auto-suspended ($autoSuspendFlagThreshold+ flags)'
          : 'Review reported',
      body: autoSuspended
          ? '$reviewerName reached $autoSuspendFlagThreshold+ flags after a report on $businessName and was suspended.'
          : 'A review by $reviewerName on $businessName was flagged for review.',
      businessId: businessId,
      targetId: reviewerUid,
    );

    return autoSuspended;
  }

  static Future<bool> _incrementAndMaybeSuspend(String userId) async {
    if (userId.isEmpty) return false;
    final userRef = _firestore.collection('users').doc(userId);
    var suspendedNow = false;

    try {
      await _firestore.runTransaction((txn) async {
        final snap = await txn.get(userRef);
        if (!snap.exists) {
          txn.set(
            userRef,
            {'totalFlagsReceived': 1},
            SetOptions(merge: true),
          );
          return;
        }
        final data = snap.data() ?? const <String, dynamic>{};
        final role = (data['role'] ?? 'user').toString();
        final currentStatus = (data['status'] ?? 'active').toString();
        final currentFlags =
            (data['totalFlagsReceived'] as num?)?.toInt() ?? 0;
        final nextFlags = currentFlags + 1;

        final updates = <String, dynamic>{
          'totalFlagsReceived': nextFlags,
        };

        if (nextFlags >= autoSuspendFlagThreshold &&
            role != 'admin' &&
            currentStatus != 'banned') {
          updates['status'] = 'banned';
          updates['banReason'] = 'auto_flag_threshold';
          updates['bannedAt'] = FieldValue.serverTimestamp();
          suspendedNow = true;
        }

        txn.update(userRef, updates);
      });
    } catch (e) {
      debugPrint('ModerationService._incrementAndMaybeSuspend failed: $e');
    }

    return suspendedNow;
  }
}
