import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/services/phone_verification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

/// Open-canvas Ethiopia (`+251`) phone OTP verification modal.
/// When [mandatory] is true (unverified owners), the modal cannot be dismissed;
/// the only exit is completing verification or signing out.
class PhoneVerificationModal extends StatefulWidget {
  final bool mandatory;

  const PhoneVerificationModal({super.key, this.mandatory = false});

  static Future<bool> show(
    BuildContext context, {
    bool mandatory = false,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: !mandatory,
      enableDrag: !mandatory,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => PhoneVerificationModal(mandatory: mandatory),
    );
    return result == true;
  }

  @override
  State<PhoneVerificationModal> createState() => _PhoneVerificationModalState();
}

class _PhoneVerificationModalState extends State<PhoneVerificationModal> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _codeSent = false;
  bool _busy = false;
  String? _sentPhone;
  String? _errorText;
  int _cooldownSec = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldownSec = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldownSec <= 1) {
        t.cancel();
        setState(() => _cooldownSec = 0);
      } else {
        setState(() => _cooldownSec--);
      }
    });
  }

  Future<void> _sendOtp() async {
    setState(() {
      _errorText = null;
      _busy = true;
    });
    try {
      final normalized =
          await PhoneVerificationService.sendOtp('+251${_phoneCtrl.text.trim()}');
      if (!mounted) return;
      setState(() {
        _sentPhone = normalized;
        _codeSent = true;
        _otpCtrl.clear();
      });
      _startCooldown();
      Sonner.success(
        context,
        'Verification code sent',
        description: 'SMS dispatched to $normalized',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    setState(() {
      _errorText = null;
      _busy = true;
    });
    try {
      final phone = await PhoneVerificationService.verifyOtp(_otpCtrl.text);
      if (!mounted) return;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        Provider.of<BusinessProvider>(context, listen: false)
            .markUserPhoneVerifiedLocally(uid, phone);
      }
      Sonner.success(
        context,
        'Account verified',
        description: 'Your verified badge is now active on Addis Guide.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    NotificationService.stopListening();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Provider.of<BusinessProvider>(context, listen: false).clearSessionData();
    Navigator.pushNamedAndRemoveUntil(context, '/welcome_page', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return PopScope(
      canPop: !widget.mandatory,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 + (bottomInset > sysBottom ? bottomInset : sysBottom),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.mandatory)
              Center(
                child: Container(
                  width: 36,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: scheme.outline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                const VerifiedBadge(size: 24),
                const SizedBox(width: 10),
                Text(
                  'ETHIOPIA (+251)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Verify Your Account',
              style: AppTypography.display(context, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              widget.mandatory
                  ? 'Business owners must verify an Ethiopian (+251) mobile number to keep Addis Guide trusted and spam-free.'
                  : 'Verify your Ethiopian (+251) phone number to display the blue checkmark on your profile and reviews.',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            if (!_codeSent) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.only(bottom: 11, right: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: scheme.outline, width: 1),
                      ),
                    ),
                    child: Text(
                      '+251',
                      style: AppTypography.numeric(
                        context,
                        size: 16,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(9),
                      ],
                      style: AppTypography.numeric(
                        context,
                        size: 17,
                        letterSpacing: 0.8,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Mobile Number',
                        hintText: '912345678',
                        filled: false,
                        fillColor: Colors.transparent,
                        contentPadding: const EdgeInsets.only(top: 6, bottom: 10),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: scheme.outline),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: accent, width: 1.6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Enter 9 digits starting with 9 or 7 (Ethio Telecom / Safaricom).',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ] else ...[
              Text(
                'Code sent to $_sentPhone',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: AppTypography.numeric(
                  context,
                  size: 26,
                  letterSpacing: 8,
                ),
                decoration: InputDecoration(
                  labelText: '6-Digit Verification Code',
                  hintText: '000000',
                  filled: false,
                  fillColor: Colors.transparent,
                  contentPadding: const EdgeInsets.only(top: 8, bottom: 10),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: scheme.outline),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: accent, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _codeSent = false;
                              _errorText = null;
                            }),
                    child: const Text('Change number'),
                  ),
                  TextButton(
                    onPressed: (_busy || _cooldownSec > 0) ? null : _sendOtp,
                    child: Text(
                      _cooldownSec > 0
                          ? 'Resend in ${_cooldownSec}s'
                          : 'Resend code',
                    ),
                  ),
                ],
              ),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _busy ? null : (_codeSent ? _verifyOtp : _sendOtp),
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: scheme.onPrimary,
                        ),
                      )
                    : Text(
                        _codeSent ? 'Verify Code' : 'Send OTP Code',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
            if (widget.mandatory) ...[
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: _busy ? null : _signOut,
                  child: Text(
                    'Sign out',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
