import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../routing/app_modules.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_widgets.dart';

/// Forgot Password (no email / SMS OTP, so it costs nothing).
///  - Staff: the Owner sets a new password in User Management > Edit User.
///  - Owner: a 6-digit code is mailed to the Owner email -> code + new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _ownerMode = false;
  bool _emailSent = false;
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _usernameController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _sendEmailCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
      _success = null;
    });
    try {
      await AuthService.ownerSendEmailCode(_usernameController.text.trim());
      if (!mounted) return;
      setState(() {
        _emailSent = true;
        _success = 'If this owner has an email, a 6-digit code was sent. '
            'It is valid for 15 minutes. Check Spam too.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetWithEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
      _success = null;
    });
    try {
      await AuthService.ownerResetWithEmail(
        username: _usernameController.text.trim(),
        otp: _codeController.text.trim(),
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      _codeController.clear();
      _passwordController.clear();
      _confirmController.clear();
      setState(() {
        _emailSent = false;
        _success = 'Password changed. Login with your new password.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AuthBrandHeader(),
          const SizedBox(height: 22),
          AuthCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: AppColors.deepBlue,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Staff')),
                    ButtonSegment(value: true, label: Text('Owner')),
                  ],
                  selected: {_ownerMode},
                  onSelectionChanged: (s) => setState(() {
                    _ownerMode = s.first;
                    _error = null;
                    _success = null;
                  }),
                ),
                const SizedBox(height: 16),
                if (_ownerMode) _ownerForm() else _staffInfo(),
                const SizedBox(height: 14),
                Center(
                  child: TextButton.icon(
                    onPressed: () => context.go(AppRoutes.login),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Back to Login'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primaryBlue,
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const AuthFooter(),
        ],
      ),
    );
  }

  Widget _staffInfo() {
    return const Text(
      'Please contact your Owner / Main Admin. They can set a new '
      'password for you from User Management > Edit User.\n\n'
      'After they change it, login with the new password. You will '
      'be logged out from the other devices.',
      style: TextStyle(color: Color(0xFF6B7684), fontSize: 13.5, height: 1.45),
    );
  }

  Widget _ownerForm() {
    if (!AppConfig.useBackend) {
      return const Text(
        'Owner password reset works with the backend (online mode).',
        style: TextStyle(color: Color(0xFF6B7684), fontSize: 13.5),
      );
    }
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'We email a 6-digit code to the Owner email. It works once '
            'and expires in 15 minutes.',
            style: TextStyle(color: Color(0xFF6B7684), fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          if (_error != null) ...[
            AuthMessage(message: _error!),
            const SizedBox(height: 12),
          ],
          if (_success != null) ...[
            AuthMessage(message: _success!, isError: false),
            const SizedBox(height: 12),
          ],
          AuthTextField(
            controller: _usernameController,
            label: 'Owner Username or Email',
            hint: 'owner  or  owner@gmail.com',
            icon: Icons.person_outline,
            enabled: !_loading,
            textInputAction: TextInputAction.next,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Enter the owner username or email'
                : null,
          ),
          if (!_emailSent) ...[
            const SizedBox(height: 18),
            AuthPrimaryButton(
              label: 'Send code to my email',
              loading: _loading,
              onPressed: _sendEmailCode,
            ),
          ] else ...[
            const SizedBox(height: 14),
            AuthTextField(
              controller: _codeController,
              label: '6-digit Code',
              hint: '123456',
              icon: Icons.vpn_key_outlined,
              enabled: !_loading,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                  ? null
                  : 'Enter the 6-digit code',
            ),
            const SizedBox(height: 14),
            AuthTextField(
              controller: _passwordController,
              label: 'New Password',
              hint: 'Minimum 8 characters',
              icon: Icons.lock_outline,
              enabled: !_loading,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility,
                    size: 20),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              validator: (v) =>
                  (v == null || v.length < 8) ? 'Minimum 8 characters' : null,
            ),
            const SizedBox(height: 14),
            AuthTextField(
              controller: _confirmController,
              label: 'Confirm New Password',
              hint: 'Re-enter new password',
              icon: Icons.lock_outline,
              enabled: !_loading,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _resetWithEmail(),
              validator: (v) =>
                  v != _passwordController.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 18),
            AuthPrimaryButton(
              label: 'Reset Password',
              loading: _loading,
              onPressed: _resetWithEmail,
            ),
            Center(
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _emailSent = false;
                            _error = null;
                            _success = null;
                          }),
                  child: const Text('Send a new code'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
