import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_colors.dart';
import 'core/widgets/auth_widgets.dart';
import 'viewmodels/auth_viewmodel.dart';

/// Login screen (View). All logic lives in [AuthViewModel].
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.viewModel});

  /// Optional injected ViewModel (useful for tests).
  final AuthViewModel? viewModel;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final AuthViewModel _viewModel;
  StreamSubscription<AuthState>? _authSubscription;
  bool _obscurePassword = true;
  bool _awaitingGoogle = false;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? AuthViewModel();
    // Google sign-in on mobile finishes in the browser; the session then
    // arrives here once the app is reopened via the redirect link.
    _authSubscription = _viewModel.authStateChanges.listen(
      (state) {
        if (_awaitingGoogle &&
            state.event == AuthChangeEvent.signedIn &&
            state.session != null) {
          _awaitingGoogle = false;
          _goToHome();
        }
      },
      onError: (Object e) => debugPrint('Auth state error: $e'),
    );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  void _goToHome() {
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/main', (route) => false);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    final ok = await _viewModel.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (ok && mounted) {
      _showSnack('Welcome back, Explorer!');
      _goToHome();
    }
  }

  Future<void> _handleForgotPassword() async {
    final ok = await _viewModel.sendPasswordReset(_emailController.text.trim());
    if (ok && mounted) {
      _showSnack('Password reset link sent. Check your email.');
    }
  }

  Future<void> _handleGoogleSignIn() async {
    _awaitingGoogle = true;
    final ok = await _viewModel.signInWithGoogle();
    if (!ok) _awaitingGoogle = false;
  }

  Future<void> _openRegister() async {
    _viewModel.clearError();
    final registeredEmail = await Navigator.pushNamed(context, '/register');
    // Register returns the email when the user still has to confirm it.
    if (registeredEmail is String && mounted) {
      _emailController.text = registeredEmail;
      _passwordController.clear();
    }
  }

  void _goBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/splash');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: authBackgroundDecoration,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) => _buildContent(context),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final error = _viewModel.errorMessage;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AuthBackButton(onTap: _goBack),
                      ),

                      const SizedBox(height: 12),

                      SizedBox(
                        width: 160,
                        height: 150,
                        child: Image.asset(
                          'assets/images/loraguide_logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.explore_rounded,
                            size: 70,
                            color: AppColors.primary,
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'Welcome to LoraGuide',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.fredoka(
                          color: AppColors.primary,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 20),

                      if (error != null) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 14),
                      ],

                      AuthTextField(
                        label: 'Email',
                        hint: 'Enter your email',
                        controller: _emailController,
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                      ),

                      const SizedBox(height: 16),

                      AuthTextField(
                        label: 'Password',
                        hint: '••••••••',
                        controller: _passwordController,
                        icon: Icons.lock_outline_rounded,
                        isPassword: true,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _handleLogin(),
                        onToggleVisibility: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),

                      const SizedBox(height: 8),

                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: _viewModel.isBusy
                              ? null
                              : _handleForgotPassword,
                          child: Text(
                            'Forgot password?',
                            style: GoogleFonts.nunito(
                              color: const Color(0xFF6E5F57),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      AuthPrimaryButton(
                        label: 'Log In',
                        isLoading: _viewModel.isLoading,
                        onTap: _viewModel.isBusy ? null : _handleLogin,
                      ),

                      const SizedBox(height: 20),

                      _buildDivider(),

                      const SizedBox(height: 18),

                      _buildGoogleButton(),

                      const Spacer(),

                      const SizedBox(height: 16),

                      _buildFooter(),

                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(
          child: Divider(color: Color(0xFFC7BCB2), thickness: 1.2),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or continue with',
            style: GoogleFonts.nunito(
              color: AppColors.secondaryText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Expanded(
          child: Divider(color: Color(0xFFC7BCB2), thickness: 1.2),
        ),
      ],
    );
  }

  Widget _buildGoogleButton() {
    return GestureDetector(
      onTap: _viewModel.isBusy ? null : _handleGoogleSignIn,
      child: Container(
        width: double.infinity,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.darkBrown, width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFD6CBC3),
              offset: Offset(0, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_viewModel.isGoogleLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(AppColors.primary),
                ),
              )
            else ...[
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFF1F3F4),
                ),
                child: Center(
                  child: Text(
                    'G',
                    style: GoogleFonts.fredoka(
                      color: const Color(0xFF4285F4),
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Continue with Google',
                style: GoogleFonts.fredoka(
                  color: AppColors.darkBrown,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

                          const Spacer(),

                          const SizedBox(height: 16),

                          // Sign up prompt
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Don't have an account? ",
                                style: GoogleFonts.nunito(
                                  color: AppColors.secondaryText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              GestureDetector(
                                onTap: _navigateToHome,
                                child: Text(
                                  'Explore as Guest',
                                  style: GoogleFonts.fredoka(
                                    color: AppColors.primary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInputSection({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType? keyboardType,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onToggleVisibility,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.fredoka(
            color: AppColors.darkBrown,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),

        Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF90BFCE),
              width: 1.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFC9E6ED),
                blurRadius: 0,
                offset: Offset(0, 3.5),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 12),

              Icon(
                icon,
                size: 18,
                color: const Color(0xFF7A6F68),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  obscureText: isPassword && obscureText,
                  style: GoogleFonts.nunito(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkBrown,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: GoogleFonts.nunito(
                      color: const Color(0xFF9E9590),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                    ),
                  ),
                ),
              ),

              if (isPassword && onToggleVisibility != null)
                IconButton(
                  icon: Icon(
                    obscureText
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                    color: const Color(0xFF7A6F68),
                  ),
                  onPressed: onToggleVisibility,
                )
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ],
    );
  }
}
