import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

/// Unified notification service combining:
/// 1) Targeted Firestore inbox (`users/{uid}/notifications`) for owner review alerts & replies
/// 2) Broadcast Firestore announcements (`announcements`) for new listings & offers
/// 3) Real-time Android local OS notifications on newly arriving items
/// 4) Best-effort external push dispatch to the existing Vercel endpoint
class NotificationService {
  NotificationService._();

  static final _firestore = FirebaseFirestore.instance;
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static StreamSubscription<QuerySnapshot>? _inboxSub;
  static StreamSubscription<QuerySnapshot>? _announcementSub;
  static StreamSubscription<QuerySnapshot>? _adminAlertSub;
  static String? _listeningUid;
  static bool _channelReady = false;
  static int _nextLocalId = 100;

  static const _channel = AndroidNotificationDetails(
    'addis_guide_alerts',
    'Addis Guide Alerts',
    channelDescription: 'New reviews, owner replies, offers, and local listings.',
    importance: Importance.high,
    priority: Priority.high,
  );

  static Future<void> _ensureChannel() async {
    if (_channelReady) return;
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(initSettings);
    _channelReady = true;
  }

  static Future<void> showLocalAlert({
    required String title,
    required String body,
  }) async {
    try {
      await _ensureChannel();
      await _localNotifications.show(
        _nextLocalId++,
        title,
        body,
        const NotificationDetails(android: _channel),
      );
    } catch (e) {
      debugPrint('showLocalAlert failed: $e');
    }
  }

  static Future<void> subscribeOwnerTopic(String ownerUid) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic('owner_$ownerUid');
    } catch (e) {
      debugPrint('subscribeOwnerTopic failed: $e');
    }
  }

  static Future<void> toggleBusinessTopic(String businessId, bool follow) async {
    try {
      if (follow) {
        await FirebaseMessaging.instance.subscribeToTopic('biz_$businessId');
      } else {
        await FirebaseMessaging.instance.unsubscribeFromTopic('biz_$businessId');
      }
    } catch (e) {
      debugPrint('toggleBusinessTopic failed: $e');
    }
  }

  /// Start real-time Firestore listeners for the active user so new reviews,
  /// replies, listings, and offers trigger live Android OS banners.
  static void startListening(
    String uid, {
    bool isOwner = false,
    bool isAdmin = false,
  }) {
    if (_listeningUid == uid) return;
    stopListening();
    _listeningUid = uid;
    if (isOwner) subscribeOwnerTopic(uid);

    if (isAdmin) {
      var adminInitialized = false;
      _adminAlertSub = _firestore
          .collection('admin_alerts')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .snapshots()
          .listen(
        (snap) {
          if (!adminInitialized) {
            adminInitialized = true;
            return;
          }
          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final d = change.doc.data();
              if (d == null || d['read'] == true) continue;
              showLocalAlert(
                title: (d['title'] ?? 'Moderation Alert').toString(),
                body: (d['body'] ?? '').toString(),
              );
            }
          }
        },
        onError: (e) => debugPrint('adminAlertSub error: $e'),
      );
      return;
    }

    var inboxInitialized = false;
    _inboxSub = _firestore
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .listen(
      (snap) {
        if (!inboxInitialized) {
          inboxInitialized = true;
          return;
        }
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final d = change.doc.data();
            if (d == null || d['read'] == true) continue;
            showLocalAlert(
              title: (d['title'] ?? 'Addis Guide').toString(),
              body: (d['body'] ?? '').toString(),
            );
          }
        }
      },
      onError: (e) => debugPrint('inboxSub error: $e'),
    );

    var annInitialized = false;
    _announcementSub = _firestore
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(15)
        .snapshots()
        .listen(
      (snap) {
        if (!annInitialized) {
          annInitialized = true;
          return;
        }
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final d = change.doc.data();
            if (d == null) continue;
            if (d['creatorId']?.toString() == uid) continue;
            showLocalAlert(
              title: (d['title'] ?? 'New on Addis Guide').toString(),
              body: (d['body'] ?? '').toString(),
            );
          }
        }
      },
      onError: (e) => debugPrint('announcementSub error: $e'),
    );
  }

  static void stopListening() {
    _inboxSub?.cancel();
    _announcementSub?.cancel();
    _adminAlertSub?.cancel();
    _inboxSub = null;
    _announcementSub = null;
    _adminAlertSub = null;
    _listeningUid = null;
  }

  /// Dispatch a moderation or verification alert straight to the Admin inbox.
  static Future<void> notifyAdmins({
    required String type,
    required String title,
    required String body,
    String businessId = '',
    String targetId = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    try {
      await _firestore.collection('admin_alerts').add({
        'type': type,
        'title': title,
        'body': body,
        'businessId': businessId,
        'targetId': targetId,
        'reporterUid': user?.uid ?? '',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('notifyAdmins failed: $e');
    }
  }

  static Future<void> notifyOwnerNewReview({
    required String ownerUid,
    required String businessId,
    required String businessName,
    required String reviewerName,
    required double rating,
  }) async {
    if (ownerUid.isEmpty) return;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == ownerUid) return;

    final title = 'New ${rating.round()}-star review';
    final body = '$reviewerName reviewed $businessName.';
    try {
      await _firestore
          .collection('users')
          .doc(ownerUid)
          .collection('notifications')
          .add({
        'type': 'new_review',
        'title': title,
        'body': body,
        'businessId': businessId,
        'creatorId': ownerUid,
        'senderId': currentUid ?? '',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('notifyOwnerNewReview firestore write failed: $e');
    }
    _dispatchRemote(
      title: title,
      message: body,
      category: 'owner_$ownerUid',
      businessId: businessId,
      creatorId: currentUid,
    );
  }

  static Future<void> notifyCustomerOwnerReply({
    required String customerUid,
    required String businessId,
    required String businessName,
  }) async {
    if (customerUid.isEmpty) return;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == customerUid) return;

    final title = 'Reply from $businessName';
    const body = 'The business owner responded to your review.';
    try {
      await _firestore
          .collection('users')
          .doc(customerUid)
          .collection('notifications')
          .add({
        'type': 'owner_reply',
        'title': title,
        'body': body,
        'businessId': businessId,
        'creatorId': currentUid ?? '',
        'senderId': currentUid ?? '',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('notifyCustomerOwnerReply failed: $e');
    }
  }

  static Future<void> notifyNewListing({
    required Map<String, dynamic> businessData,
    required String businessId,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final name = (businessData['name'] ?? 'New Business').toString();
    final city = (businessData['city'] ?? 'Addis Ababa').toString();
    final title = 'New listing in $city';
    final body = '$name just joined Addis Guide.';

    try {
      await _firestore.collection('announcements').add({
        'type': 'new_listing',
        'title': title,
        'body': body,
        'businessId': businessId,
        'creatorId': user?.uid ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('notifyNewListing announcement write failed: $e');
    }
    _dispatchRemote(
      title: title,
      message: body,
      category: 'business_updates',
      businessId: businessId,
      creatorId: user?.uid,
    );
  }

  static Future<void> notifyNewOffer({
    required String businessId,
    required String businessName,
    required String offerTitle,
    required String discount,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final label = discount.trim().isNotEmpty ? '${discount.trim()} · ' : '';
    final title = 'New offer at $businessName';
    final body = '$label$offerTitle';
    try {
      await _firestore.collection('announcements').add({
        'type': 'new_offer',
        'title': title,
        'body': body,
        'businessId': businessId,
        'creatorId': user?.uid ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('notifyNewOffer failed: $e');
    }
    _dispatchRemote(
      title: title,
      message: body,
      category: 'biz_$businessId',
      businessId: businessId,
      creatorId: user?.uid,
    );
  }

  static Future<void> _dispatchRemote({
    required String title,
    required String message,
    required String category,
    required String businessId,
    String? creatorId,
  }) async {
    try {
      await http
          .post(
            Uri.parse('https://localbusinesnode.vercel.app/api/send'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'title': title,
              'message': message,
              'category': category,
              'businessId': businessId,
              'creatorId': creatorId,
              'creator_id': creatorId,
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (e) {
      debugPrint('Remote push skipped: $e');
    }
  }
}
