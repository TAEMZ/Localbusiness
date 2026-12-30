import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AdminService {
  static final _firestore = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;
  static final _googleSignIn = GoogleSignIn();

  /// Verify admin access via either `admins/{uid}` or `users/{uid}.role == 'admin'`.
  static Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final adminDoc =
          await _firestore.collection('admins').doc(user.uid).get();
      if (adminDoc.exists) return true;

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      return userDoc.exists && userDoc.data()?['role'] == 'admin';
    } catch (e) {
      debugPrint('Error checking admin status: $e');
      return false;
    }
  }

  static Future<void> _writeAuditLog({
    required String action,
    required String targetType,
    required String targetId,
    required String targetLabel,
    String details = '',
  }) async {
    final admin = _auth.currentUser;
    try {
      await _firestore.collection('admin_audit_logs').add({
        'action': action,
        'targetType': targetType,
        'targetId': targetId,
        'targetLabel': targetLabel,
        'details': details,
        'adminUid': admin?.uid ?? '',
        'adminEmail': admin?.email ?? 'Admin',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Audit log write failed: $e');
    }
  }

  static Stream<QuerySnapshot> getFlaggedBusinesses() {
    return _firestore
        .collection('businesses')
        .where('flags', isGreaterThan: 0)
        .orderBy('flags', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot> getFlaggedReviews() {
    return _firestore
        .collectionGroup('reviews')
        .where('flags', isGreaterThan: 0)
        .orderBy('flags', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot> getFlaggedUsers() {
    return _firestore
        .collection('users')
        .where('totalFlagsReceived', isGreaterThan: 0)
        .orderBy('totalFlagsReceived', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot> getSuspendedUsers() {
    return _firestore
        .collection('users')
        .where('status', isEqualTo: 'banned')
        .snapshots();
  }

  static Stream<QuerySnapshot> getAuditLogs() {
    return _firestore
        .collection('admin_audit_logs')
        .orderBy('createdAt', descending: true)
        .limit(80)
        .snapshots();
  }

  static Future<void> _decrementUserFlags(String? userId, int amount) async {
    if (userId == null || userId.isEmpty || amount <= 0) return;
    final userRef = _firestore.collection('users').doc(userId);
    await _firestore.runTransaction((txn) async {
      final snap = await txn.get(userRef);
      if (!snap.exists) return;
      final current = (snap.data()?['totalFlagsReceived'] as num?)?.toInt() ?? 0;
      final updated = (current - amount).clamp(0, 1 << 30);
      txn.update(userRef, {'totalFlagsReceived': updated});
    });
  }

  static Future<void> clearBusinessFlags(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final flags = (data['flags'] as num?)?.toInt() ?? 0;
    final creatorId = data['creatorId']?.toString();
    final name = (data['name'] ?? doc.id).toString();

    await doc.reference.update({
      'flags': 0,
      'flaggedAt': FieldValue.delete(),
      'flaggedBy': FieldValue.delete(),
    });
    await _decrementUserFlags(creatorId, flags);
    await _writeAuditLog(
      action: 'DISMISSED_FLAGS',
      targetType: 'listing',
      targetId: doc.id,
      targetLabel: name,
      details: 'Cleared $flags flag(s)',
    );
  }

  static Future<void> deleteBusiness(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final flags = (data['flags'] as num?)?.toInt() ?? 0;
    final creatorId = data['creatorId']?.toString();
    final name = (data['name'] ?? doc.id).toString();

    await doc.reference.delete();
    await _decrementUserFlags(creatorId, flags);
    await _writeAuditLog(
      action: 'DELETED_LISTING',
      targetType: 'listing',
      targetId: doc.id,
      targetLabel: name,
    );
  }

  static Future<void> clearReviewFlags(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final flags = (data['flags'] as num?)?.toInt() ?? 0;
    final reviewerId = doc.reference.parent.parent?.id;
    final reviewer = (data['name'] ?? 'Customer').toString();

    await doc.reference.update({
      'flags': 0,
      'flaggedAt': FieldValue.delete(),
      'flaggedBy': FieldValue.delete(),
    });
    await _decrementUserFlags(reviewerId, flags);
    await _writeAuditLog(
      action: 'DISMISSED_FLAGS',
      targetType: 'review',
      targetId: doc.id,
      targetLabel: 'Review by $reviewer',
      details: 'Cleared $flags flag(s)',
    );
  }

  static Future<void> deleteReview(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final flags = (data['flags'] as num?)?.toInt() ?? 0;
    final reviewerId = doc.reference.parent.parent?.id;
    final reviewer = (data['name'] ?? 'Customer').toString();

    await doc.reference.delete();
    await _decrementUserFlags(reviewerId, flags);
    await _writeAuditLog(
      action: 'DELETED_REVIEW',
      targetType: 'review',
      targetId: doc.id,
      targetLabel: 'Review by $reviewer',
    );
  }

  static Future<void> resetUserFlags(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final email = (data['email'] ?? doc.id).toString();
    await doc.reference.update({'totalFlagsReceived': 0});
    await _writeAuditLog(
      action: 'RESET_FLAGS',
      targetType: 'account',
      targetId: doc.id,
      targetLabel: email,
    );
  }

  static Future<void> setUserBanned(DocumentSnapshot doc, bool banned) async {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final email = (data['email'] ?? doc.id).toString();
    await doc.reference.update({
      'status': banned ? 'banned' : 'active',
      'banReason': banned ? 'manual_admin' : FieldValue.delete(),
      'bannedAt': banned ? FieldValue.serverTimestamp() : FieldValue.delete(),
    });
    await _writeAuditLog(
      action: banned ? 'SUSPENDED_ACCOUNT' : 'RESTORED_ACCOUNT',
      targetType: 'account',
      targetId: doc.id,
      targetLabel: email,
    );
  }

  static Future<void> deleteUser(String userId, {String? email}) async {
    await _firestore.collection('users').doc(userId).delete();
    await _writeAuditLog(
      action: 'DELETED_ACCOUNT',
      targetType: 'account',
      targetId: userId,
      targetLabel: email ?? userId,
    );
  }

  static Future<void> logout() async {
    try {
      if (_googleSignIn.currentUser != null) {
        await _googleSignIn.signOut();
      }
    } catch (_) {}
    await _auth.signOut();
  }
}
