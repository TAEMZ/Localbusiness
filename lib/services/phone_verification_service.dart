import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:localbusiness/consts.dart';

/// Ethiopia-only (`+251`) SMS OTP verification service backed by
/// `sms-gateway-hub.vercel.app` and Cloud Firestore.
class PhoneVerificationService {
  PhoneVerificationService._();

  static const Duration otpValidity = Duration(minutes: 5);
  static const Duration resendCooldown = Duration(seconds: 60);
  static const int maxAttempts = 5;

  static final _firestore = FirebaseFirestore.instance;

  /// Normalizes user input into strict E.164 Ethiopian mobile format (`+2519XXXXXXXX`
  /// or `+2517XXXXXXXX`). Returns `null` if invalid or non-Ethiopian.
  static String? normalizeEthiopianPhone(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleaned.isEmpty) return null;

    // Reject explicit non-Ethiopian country codes.
    if (cleaned.startsWith('+') && !cleaned.startsWith('+251')) {
      return null;
    }

    String national;
    if (cleaned.startsWith('+251')) {
      national = cleaned.substring(4);
    } else if (cleaned.startsWith('251')) {
      national = cleaned.substring(3);
    } else if (cleaned.startsWith('0')) {
      national = cleaned.substring(1);
    } else {
      national = cleaned;
    }

    if (!RegExp(r'^[97]\d{8}$').hasMatch(national)) {
      return null;
    }

    // Reject obvious dummy repeated numbers such as 911111111 or 900000000.
    if (RegExp(r'^[97](\d)\1{7}$').hasMatch(national)) {
      return null;
    }

    return '+251$national';
  }

  static String _generateOtpCode() {
    final rnd = Random.secure();
    final value = 100000 + rnd.nextInt(900000);
    return value.toString();
  }

  static DocumentReference<Map<String, dynamic>> _otpDoc(String uid) =>
      _firestore.collection('users').doc(uid).collection('phoneOtp').doc('active');

  static Future<bool> isUserPhoneVerified(String uid) async {
    try {
      final snap = await _firestore.collection('users').doc(uid).get();
      return snap.data()?['phoneVerified'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Generates a 6-digit OTP, stores expiry/attempt metadata under the user's
  /// Firestore document, and dispatches the SMS through the custom gateway.
  static Future<String> sendOtp(String rawPhoneInput) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in first.');
    }

    final normalized = normalizeEthiopianPhone(rawPhoneInput);
    if (normalized == null) {
      throw Exception(
        'Enter a valid Ethiopian mobile number (+251 9XXXXXXXX or +251 7XXXXXXXX).',
      );
    }

    final docRef = _otpDoc(user.uid);
    final existing = await docRef.get();
    if (existing.exists) {
      final sentAt = (existing.data()?['sentAt'] as Timestamp?)?.toDate();
      if (sentAt != null) {
        final elapsed = DateTime.now().difference(sentAt);
        if (elapsed < resendCooldown) {
          final waitSec = (resendCooldown - elapsed).inSeconds.clamp(1, 60);
          throw Exception('Please wait $waitSec seconds before resending.');
        }
      }
    }

    final code = _generateOtpCode();
    final expiresAt = DateTime.now().add(otpValidity);
    final idempotencyKey =
        'otp-${user.uid}-${DateTime.now().millisecondsSinceEpoch}';

    final response = await http.post(
      Uri.parse(smsGatewayUrl),
      headers: {
        'Authorization': 'Bearer $smsGatewayApiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'to': normalized,
        'body': 'Your Addis Guide verification code is $code. Expires in 5 minutes.',
        'priority': 'OTP',
        'idempotencyKey': idempotencyKey,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint(
        'SMS gateway returned HTTP ${response.statusCode}: ${response.body}',
      );
      throw Exception(
        'Unable to send SMS right now (status ${response.statusCode}). Please try again.',
      );
    }

    await docRef.set({
      'phone': normalized,
      'code': code,
      'attempts': 0,
      'sentAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(expiresAt),
    });

    return normalized;
  }

  /// Validates the entered 6-digit OTP against Firestore metadata and marks
  /// the user's account as phone-verified (`phoneVerified: true`).
  static Future<String> verifyOtp(String enteredCode) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in first.');
    }

    final cleanCode = enteredCode.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(cleanCode)) {
      throw Exception('Enter the 6-digit verification code.');
    }

    final docRef = _otpDoc(user.uid);
    final snap = await docRef.get();
    if (!snap.exists) {
      throw Exception('No active code found. Please request a new OTP.');
    }

    final data = snap.data() ?? const <String, dynamic>{};
    final storedCode = (data['code'] ?? '').toString();
    final phone = (data['phone'] ?? '').toString();
    final attempts = (data['attempts'] as num?)?.toInt() ?? 0;
    final expiresAt = (data['expiresAt'] as Timestamp?)?.toDate();

    if (attempts >= maxAttempts) {
      throw Exception('Too many incorrect attempts. Request a new code.');
    }

    if (expiresAt == null || DateTime.now().isAfter(expiresAt)) {
      throw Exception('This code has expired. Please request a new OTP.');
    }

    if (cleanCode != storedCode) {
      await docRef.update({'attempts': attempts + 1});
      final remaining = (maxAttempts - attempts - 1).clamp(0, maxAttempts);
      throw Exception(
        remaining > 0
            ? 'Incorrect code. $remaining attempts remaining.'
            : 'Too many incorrect attempts. Request a new code.',
      );
    }

    await _firestore.collection('users').doc(user.uid).set({
      'phoneVerified': true,
      'verifiedPhone': phone,
      'phoneVerifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await docRef.delete();
    return phone;
  }
}
