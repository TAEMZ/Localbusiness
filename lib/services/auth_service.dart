import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password is too weak. Choose a stronger password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }

  // Sign Up
  Future<UserModel?> signUp(String email, String password, String role) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = result.user;

      if (user != null) {
        await _firestore.collection('users').doc(user.uid).set({
          'email': email,
          'role': role,
          'created_at': FieldValue.serverTimestamp(),
        });

        return UserModel(uid: user.uid, email: email, role: role);
      }
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('Sign Up Error: ${e.code} ${e.message}');
      throw AuthException(_mapFirebaseError(e));
    } catch (e) {
      debugPrint('Sign Up Error: $e');
      throw const AuthException('Unable to create account. Please try again.');
    }
  }

  // Login
  Future<UserModel?> login(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = result.user;

      if (user != null) {
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        final data = userDoc.data();
        if (data != null) {
          if ((data['status'] ?? 'active') == 'banned') {
            await _auth.signOut();
            throw const AuthException(
              'This account has been suspended by an administrator.',
            );
          }
          return UserModel(
            uid: user.uid,
            email: data['email'] ?? user.email ?? email,
            role: data['role'] ?? 'user',
          );
        }
        throw const AuthException(
          'Account profile not found. Please contact support.',
        );
      }
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('Login Error: ${e.code} ${e.message}');
      throw AuthException(_mapFirebaseError(e));
    } on AuthException {
      rethrow;
    } catch (e) {
      debugPrint('Login Error: $e');
      throw const AuthException('Sign in failed. Please try again.');
    }
  }

  // Reset Password
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      debugPrint('Reset Password Error: ${e.code} ${e.message}');
      throw AuthException(_mapFirebaseError(e));
    }
  }

  // Google Sign-In
  Future<UserModel?> signInWithGoogle(String requestedRole) async {
    try {
      // Only clear a cached Google session when one is actually present — avoids
      // an extra blocking Play Services IPC round-trip on cold sign-ins.
      if (_googleSignIn.currentUser != null) {
        await _googleSignIn.signOut();
      }
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // User canceled picker

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await _auth.signInWithCredential(credential);
      final user = result.user;

      if (user != null) {
        final userRef = _firestore.collection('users').doc(user.uid);
        final userDoc = await userRef.get();

        if (userDoc.exists) {
          if ((userDoc.data()?['status'] ?? 'active') == 'banned') {
            await _auth.signOut();
            await _googleSignIn.signOut();
            throw const AuthException(
              'This account has been suspended by an administrator.',
            );
          }
          final actualRole = userDoc.data()?['role'] ?? 'user';
          if (actualRole != requestedRole && actualRole != 'admin') {
            await _auth.signOut();
            await _googleSignIn.signOut();
            throw AuthException(
              'This account is registered as a ${actualRole == 'owner' ? 'business owner' : 'user'}. Switch sections to sign in.',
            );
          }
          return UserModel(
            uid: user.uid,
            email: user.email ?? '',
            role: actualRole,
          );
        } else {
          await userRef.set({
            'email': user.email,
            'role': requestedRole,
            'created_at': FieldValue.serverTimestamp(),
          });
          return UserModel(
            uid: user.uid,
            email: user.email ?? '',
            role: requestedRole,
          );
        }
      }
      return null;
    } on AuthException {
      rethrow;
    } on PlatformException catch (e) {
      debugPrint('Google Sign-In PlatformException: ${e.code} ${e.message}');
      if (e.message != null && e.message!.contains('ApiException: 10')) {
        throw const AuthException(
          'Google Sign-In is not configured for this build (missing SHA-1 / OAuth client in Firebase Console).',
        );
      }
      throw AuthException(
        e.message ?? 'Google Sign-In failed. Please try again.',
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('Google Sign-In Firebase Error: ${e.code} ${e.message}');
      throw AuthException(_mapFirebaseError(e));
    } catch (e) {
      debugPrint('Google Sign-In Error: $e');
      throw const AuthException('Google Sign-In failed. Please try again.');
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
    } catch (e) {
      debugPrint('Logout Error: $e');
    }
  }
}
