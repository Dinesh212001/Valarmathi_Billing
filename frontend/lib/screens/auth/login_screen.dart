
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validators.dart';
import '../../models/auth/app_user.dart';
import '../../models/auth/mock_auth.dart';
import '../../models/auth/user_store.dart';
import '../../routing/app_modules.dart';
import '../../widgets/auth_widgets.dart';

/// Static and responsive Login Screen.
/// Backend mode (default): username or mobile + password -> POST /api/auth/login.
/// Offline mode (USE_BACKEND=false): MockAuth / UserStore demo users.
class LoginScreen extends StatefulWidget {
  final void Function(AppUser user) onLoginSuccess;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _loading = false;

  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _errorMessage = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _loading = true;
    });

    AppUser? user;
    String? error;

    if (AppConfig.useBackend) {
      // Real login: Node.js backend (username or mobile number + password)
      try {
        user = await AuthService.login(
          _usernameController.text.trim(),
          _passwordController.text,
        );
      } on ApiException catch (e) {
        error = e.message;
      }
    } else {
      // Offline demo: local mock users
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final result = UserStore.instance.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );
      user = result.user;
      error = result.error;
    }

    if (!mounted) return;

    if (user == null) {
      setState(() {
        _loading = false;
        _errorMessage = error ?? 'Login failed';
      });
      return;
    }

    setState(() {
      _loading = false;
    });

    widget.onLoginSuccess(user);
  }

  void _fillDemo(AppUser user) {
    setState(() {
      _usernameController.text = user.mobile;
      _passwordController.text = user.password;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final screenHeight = constraints.maxHeight;
            final screenWidth = constraints.maxWidth;

            final compact = screenHeight < 760;
            final horizontalPadding = screenWidth < 600 ? 20.0 : 32.0;

            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: screenHeight,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: compact ? 12 : 24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 460,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildLoginCard(compact),
                          SizedBox(height: compact ? 12 : 18),
                          const AuthFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoginCard(bool compact) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 20 : 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5E9F0),
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D172B4D),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: AuthBrandHeader(compact: compact),
            ),

            SizedBox(height: compact ? 14 : 22),

            Text(
              'Welcome Back!',
              style: TextStyle(
                color: AppColors.deepBlue,
                fontSize: compact ? 22 : 24,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 4),

            const Text(
              'Sign in to continue to your account',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),

            SizedBox(height: compact ? 14 : 20),

            if (_errorMessage != null) ...[
              AuthMessage(message: _errorMessage!),
              const SizedBox(height: 12),
            ],

            AuthTextField(
              controller: _usernameController,
              label: 'Username / Mobile Number',
              hint: 'Enter username or mobile number',
              icon: Icons.person_outline,
              enabled: !_loading,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              inputFormatters: Validators.loginIdentifierInput,
              validator: Validators.loginIdentifier,
            ),

            SizedBox(height: compact ? 12 : 16),

            AuthTextField(
              controller: _passwordController,
              label: 'Password',
              hint: 'Enter your password',
              icon: Icons.lock_outline,
              enabled: !_loading,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _login(),
              validator: Validators.loginPassword,
              suffix: IconButton(
                tooltip: _obscurePassword
                    ? 'Show password'
                    : 'Hide password',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: const Color(0xFF6B7684),
                ),
                onPressed: _loading
                    ? null
                    : () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
              ),
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                SizedBox(
                  height: 24,
                  width: 24,
                  child: Checkbox(
                    value: _rememberMe,
                    activeColor: AppColors.primaryBlue,
                    side: const BorderSide(
                      color: Color(0xFF8A94A3),
                    ),
                    onChanged: _loading
                        ? null
                        : (value) {
                            setState(() {
                              _rememberMe = value ?? false;
                            });
                          },
                  ),
                ),

                const SizedBox(width: 8),

                const Expanded(
                  child: Text(
                    'Remember Me',
                    style: TextStyle(
                      color: Color(0xFF3B4658),
                      fontSize: 13,
                    ),
                  ),
                ),

                TextButton(
                  onPressed: _loading
                      ? null
                      : () {
                          context.push(AppRoutes.forgotPassword);
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text(
                    'Forgot Password?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            SizedBox(height: compact ? 10 : 14),

            AuthPrimaryButton(
              label: 'Login',
              loading: _loading,
              onPressed: _login,
            ),

            // Demo role chips only in offline mode (no real passwords on screen).
            if (!AppConfig.useBackend) ...[
              SizedBox(height: compact ? 12 : 18),
              _DemoCredentials(
                compact: compact,
                onSelect: _loading ? null : _fillDemo,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Demo credentials for testing the three roles.
class _DemoCredentials extends StatelessWidget {
  final void Function(AppUser user)? onSelect;
  final bool compact;

  const _DemoCredentials({
    required this.onSelect,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Demo login (mock data) - tap a role to fill',
            style: TextStyle(
              color: Color(0xFF6B7684),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final user in UserStore.instance.users.where(
                (user) => MockAuth.seedUsers.any(
                  (seed) => seed.id == user.id,
                ),
              ))
                ActionChip(
                  label: Text(user.role.label),
                  labelStyle: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  backgroundColor: Colors.white,
                  side: const BorderSide(
                    color: AppColors.border,
                  ),
                  onPressed: onSelect == null
                      ? null
                      : () => onSelect!(user),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
