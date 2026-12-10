import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/theme/app_colors.dart';
import 'core/widgets/auth_widgets.dart';
import 'services/auth_service.dart';
import 'viewmodels/auth_viewmodel.dart';

/// Register screen (View). All logic lives in [AuthViewModel].
///
/// Pops with the registered email (a String) when the user must confirm
/// their email first, so the login screen can prefill it.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.viewModel});

  /// Optional injected ViewModel (useful for tests).
  final AuthViewModel? viewModel;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  late final AuthViewModel _viewModel;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? AuthViewModel();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final outcome = await _viewModel.register(
      username: _usernameController.text.trim(),
      email: email,
      password: _passwordController.text,
      confirmPassword: _confirmController.text,
    );
    if (!mounted || outcome == null) return;

    switch (outcome) {
      case SignUpOutcome.signedIn:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account created. Welcome to LoraGuide!'),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/main',
          (route) => false,
          arguments: true,
        );
      case SignUpOutcome.needsEmailConfirmation:
        await _showConfirmEmailDialog(email);
        if (mounted) Navigator.pop(context, email);
    }
  }

  Future<void> _showConfirmEmailDialog(String email) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Check your email',
          style: GoogleFonts.fredoka(
            fontWeight: FontWeight.w700,
            color: AppColors.darkBrown,
          ),
        ),
        content: Text(
          'We sent a confirmation link to $email.\n\n'
          'Open it to activate your account, then log in.',
          style: GoogleFonts.nunito(fontWeight: FontWeight.w600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Go to Log In',
              style: GoogleFonts.fredoka(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _goBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/login');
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

                      const SizedBox(height: 8),

                      SizedBox(
                        width: 110,
                        height: 100,
                        child: Image.asset(
                          'assets/images/loraguide_logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.explore_rounded,
                            size: 60,
                            color: AppColors.primary,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Create your account',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.fredoka(
                          color: AppColors.primary,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'Join the hunt for Sarawak cultural gems',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.nunito(
                          color: AppColors.secondaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 20),

                      if (error != null) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 14),
                      ],

                      AuthTextField(
                        label: 'Username',
                        hint: 'e.g. kuching_explorer',
                        controller: _usernameController,
                        icon: Icons.person_outline_rounded,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newUsername],
                      ),

                      const SizedBox(height: 14),

                      AuthTextField(
                        label: 'Email',
                        hint: 'Enter your email',
                        controller: _emailController,
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                      ),

                      const SizedBox(height: 14),

                      AuthTextField(
                        label: 'Password',
                        hint:
                            'At least ${AuthViewModel.minPasswordLength} characters',
                        controller: _passwordController,
                        icon: Icons.lock_outline_rounded,
                        isPassword: true,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        onToggleVisibility: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),

                      const SizedBox(height: 14),

                      AuthTextField(
                        label: 'Confirm password',
                        hint: 'Re-enter your password',
                        controller: _confirmController,
                        icon: Icons.lock_outline_rounded,
                        isPassword: true,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _handleRegister(),
                        onToggleVisibility: () {
                          setState(() => _obscureConfirm = !_obscureConfirm);
                        },
                      ),

                      const SizedBox(height: 24),

                      AuthPrimaryButton(
                        label: 'Sign Up',
                        isLoading: _viewModel.isLoading,
                        onTap: _viewModel.isBusy ? null : _handleRegister,
                      ),

                      const Spacer(),

                      const SizedBox(height: 16),

                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Already have an account? ',
                            style: GoogleFonts.nunito(
                              color: AppColors.secondaryText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: _viewModel.isBusy ? null : _goBack,
                            child: Text(
                              'Log In',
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
          ),
        );
      },
    );
  }
}
