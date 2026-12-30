import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/custom_text_field.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import '../../services/auth_service.dart';

class AuthModal extends StatefulWidget {
  final String role; // 'user' or 'owner'
  final bool isBottomSheet;

  const AuthModal({
    super.key,
    required this.role,
    this.isBottomSheet = false,
  });

  @override
  State<AuthModal> createState() => _AuthModalState();
}

class _AuthModalState extends State<AuthModal> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isObscured = true;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _hasMinLength => _passwordController.text.length >= 8;
  bool get _hasUppercase => _passwordController.text.contains(RegExp(r'[A-Z]'));
  bool get _hasNumber => _passwordController.text.contains(RegExp(r'[0-9]'));
  bool get _hasSpecial =>
      _passwordController.text.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
  bool get _allPasswordRulesMet =>
      _hasMinLength && _hasUppercase && _hasNumber && _hasSpecial;

  void _setMode(bool isLogin) {
    if (_isLogin == isLogin) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isLogin = isLogin;
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  Future<void> _authenticate() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Please enter your password.');
      return;
    }
    if (!_isLogin && !_allPasswordRulesMet) {
      setState(
        () => _errorMessage =
            'Please meet all password requirements before creating your account.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = _isLogin
          ? await _authService.login(email, password)
          : await _authService.signUp(email, password, widget.role);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (user == null) {
        setState(
          () => _errorMessage = 'Authentication failed. Please try again.',
        );
        return;
      }

      if (user.role != widget.role && user.role != 'admin') {
        await _authService.logout();
        if (!mounted) return;
        setState(
          () => _errorMessage =
              'This account belongs to the ${user.role == 'owner' ? 'business owner' : 'user'} section.',
        );
        return;
      }

      _routeForRole(user.role);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Something went wrong. Please try again.';
      });
    }
  }

  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _infoMessage = null;
        _errorMessage = 'Enter your email address first to reset your password.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      await _authService.resetPassword(email);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _infoMessage = 'Password reset link sent to $email.';
      });
      Sonner.success(
        context,
        'Reset link sent',
        description: 'Check $email to reset your password.',
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to send reset email right now.';
      });
    }
  }

  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final user = await _authService.signInWithGoogle(widget.role);
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);

      if (user == null) {
        // User canceled the Google account picker
        return;
      }

      _routeForRole(user.role);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isGoogleLoading = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGoogleLoading = false;
        _errorMessage = 'Google Sign-In failed. Please try again.';
      });
    }
  }

  void _routeForRole(String role) {
    final route = switch (role) {
      'admin' => '/admin_dashboard',
      'owner' => '/owner_dashboard',
      _ => '/user_home',
    };
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final systemBottom = MediaQuery.of(context).viewPadding.bottom;
    final bottomPadding = bottomInset > systemBottom ? bottomInset : systemBottom;

    final isOwner = widget.role == 'owner';
    final busy = _isLoading || _isGoogleLoading;

    final cardContent = Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: widget.isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(24))
            : BorderRadius.circular(24),
        border: Border.all(
          color: scheme.outline,
          width: 1,
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          widget.isBottomSheet ? 12 : 20,
          24,
          28 + (widget.isBottomSheet ? bottomPadding : 0),
        ),
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.isBottomSheet) ...[
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.outline,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Header
                Row(
                  children: [
                    const BrandMark(size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isLogin
                                ? 'Sign In to Account'
                                : (isOwner
                                    ? 'Create Business Account'
                                    : 'Create Account'),
                            style: AppTypography.display(context, size: 22),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isOwner
                                ? 'Business Owner Access'
                                : 'Customer Discovery Access',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Close',
                      icon: Icon(
                        Icons.close_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Segmented Mode Switcher
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Row(
                    children: [
                      _SegmentButton(
                        label: localization.login,
                        selected: _isLogin,
                        onTap: busy ? null : () => _setMode(true),
                      ),
                      _SegmentButton(
                        label: localization.sign_up,
                        selected: !_isLogin,
                        onTap: busy ? null : () => _setMode(false),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Inline Error / Info Banner
                if (_errorMessage != null) ...[
                  _FeedbackBanner(
                    message: _errorMessage!,
                    isError: true,
                  ),
                  const SizedBox(height: 16),
                ] else if (_infoMessage != null) ...[
                  _FeedbackBanner(
                    message: _infoMessage!,
                    isError: false,
                  ),
                  const SizedBox(height: 16),
                ],

                // Email Field
                CustomTextField(
                  labelText: localization.email,
                  hintText: 'name@example.com',
                  controller: _emailController,
                  isEmailField: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                ),
                const SizedBox(height: 14),

                // Password Field
                CustomTextField(
                  labelText: 'Password',
                  hintText: _isLogin
                      ? 'Enter your password'
                      : 'Create a strong password',
                  controller: _passwordController,
                  isObscureText: _isObscured,
                  textInputAction: TextInputAction.done,
                  autofillHints: [
                    _isLogin
                        ? AutofillHints.password
                        : AutofillHints.newPassword,
                  ],
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  onChanged: (_) {
                    if (!_isLogin) setState(() {});
                  },
                  onFieldSubmitted: (_) => _authenticate(),
                  suffixIcon: IconButton(
                    tooltip: _isObscured ? 'Show password' : 'Hide password',
                    icon: Icon(
                      _isObscured
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => setState(() => _isObscured = !_isObscured),
                  ),
                ),

                if (_isLogin) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : _resetPassword,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 36),
                      ),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  _PasswordChecklist(
                    hasMinLength: _hasMinLength,
                    hasUppercase: _hasUppercase,
                    hasNumber: _hasNumber,
                    hasSpecial: _hasSpecial,
                  ),
                ],

                const SizedBox(height: 20),

                // Primary Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: busy ? null : _authenticate,
                    child: _isLoading
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.3,
                              color: scheme.onPrimary,
                            ),
                          )
                        : Text(
                            _isLogin
                                ? localization.login
                                : localization.sign_up,
                          ),
                  ),
                ),

                const SizedBox(height: 18),

                // Divider
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        localization.or_continue_with,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),

                const SizedBox(height: 16),

                // Outlined Full-Width Google Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton(
                    onPressed: busy ? null : _signInWithGoogle,
                    child: _isGoogleLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: scheme.primary,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/images/google.png',
                                width: 20,
                                height: 20,
                              ),
                              const SizedBox(width: 10),
                              const Text('Continue with Google'),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.isBottomSheet) {
      return cardContent;
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: cardContent,
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Expanded(
      child: Material(
        color: selected ? scheme.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: selected ? Border.all(color: scheme.outline) : null,
            ),
            child: Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordChecklist extends StatelessWidget {
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasNumber;
  final bool hasSpecial;

  const _PasswordChecklist({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasNumber,
    required this.hasSpecial,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          _RequirementItem(label: '8+ characters', met: hasMinLength),
          _RequirementItem(label: '1 uppercase', met: hasUppercase),
          _RequirementItem(label: '1 number', met: hasNumber),
          _RequirementItem(label: '1 special char', met: hasSpecial),
        ],
      ),
    );
  }
}

class _RequirementItem extends StatelessWidget {
  final String label;
  final bool met;

  const _RequirementItem({required this.label, required this.met});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = met ? scheme.primary : scheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 15,
          color: color,
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _FeedbackBanner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isError ? scheme.errorContainer : scheme.primaryContainer;
    final fg = isError ? scheme.error : scheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: fg,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
