import 'live_translated_text.dart';
import 'package:flutter/material.dart';
import 'app_localizations.dart';
import 'otp_service.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController otpController = TextEditingController();
  final TextEditingController newPasswordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool isLoading = false;
  bool otpSent = false;
  bool showPassword = false;
  String errorMessage = '';
  String successMessage = '';

  @override
  void dispose() {
    emailController.dispose();
    otpController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  /// Step 1: Request password reset OTP to email.
  /// Uses the hardened password-reset challenge, while OTP delivery itself
  /// remains frontend-owned through the configured Gmail SMTP sender.
  Future<void> sendResetOTP() async {
    final email = emailController.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.') || email.contains(' ')) {
      setState(() => errorMessage = 'Please enter a valid email');
      return;
    }
    setState(() { isLoading = true; errorMessage = ''; successMessage = ''; });
    try {
      final result = await OTPService.sendPasswordResetOTP(email);
      if (!mounted) return;
      if (result['success'] == true) {
        setState(() { otpSent = true; successMessage = 'If the account exists, a reset code has been sent.'; });
      } else {
        setState(() => errorMessage = result['message']?.toString() ?? 'Unable to request a reset code.');
      }
    } catch (_) {
      if (mounted) setState(() => errorMessage = 'Unable to request a reset code. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();
    final otp = otpController.text.trim();
    final newPass = newPasswordController.text;
    final confirmPass = confirmPasswordController.text;
    if (otp.length != 6 || !RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      setState(() => errorMessage = 'Enter the 6-digit OTP');
      return;
    }
    if (newPass.length < 8 || newPass.length > 128 || newPass.trim().isEmpty) {
      setState(() => errorMessage = 'Password must be between 8 and 128 characters');
      return;
    }
    if (newPass != confirmPass) {
      setState(() => errorMessage = 'Passwords do not match');
      return;
    }
    setState(() { isLoading = true; errorMessage = ''; successMessage = ''; });
    try {
      final result = await OTPService.completePasswordReset(email: email, otp: otp, newPassword: newPass);
      if (!mounted) return;
      if (result['success'] == true) {
        setState(() => successMessage = 'Password reset successful! Redirecting to login...');
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      } else {
        setState(() => errorMessage = result['message']?.toString() ?? 'Invalid or expired code.');
      }
    } catch (_) {
      if (mounted) setState(() => errorMessage = 'Unable to reset password. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const LiveTranslatedText('Reset Password'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const SizedBox(height: 20),
            LiveTranslatedText(
              'Forgot Password?',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            LiveTranslatedText(
              'Enter your email to receive a password reset code',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // Error Message
            if (errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    border: Border.all(color: Colors.red),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: LiveTranslatedText(
                    errorMessage,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ),

            // Success Message
            if (successMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    border: Border.all(color: Colors.green),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: LiveTranslatedText(
                    successMessage,
                    style: const TextStyle(color: Colors.green),
                  ),
                ),
              ),

            // Step 1: Email Input
            if (!otpSent) ...[
              TextField(
                controller: emailController,
                decoration: InputDecoration(
                  label: LiveTranslatedText('Email Address'),
                  prefixIcon: const Icon(Icons.email),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  enabled: !isLoading,
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: isLoading ? null : sendResetOTP,
                icon: const Icon(Icons.send),
                label: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const LiveTranslatedText('Send Reset Code'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],

            // Step 2: OTP & Password Reset
            if (otpSent) ...[
              // Email display (read-only)
              TextField(
                controller: emailController,
                decoration: InputDecoration(
                  label: LiveTranslatedText('Email Address'),
                  prefixIcon: const Icon(Icons.email),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  enabled: false,
                ),
                readOnly: true,
              ),
              const SizedBox(height: 16),

              // OTP Input
              TextField(
                controller: otpController,
                decoration: InputDecoration(
                  label: LiveTranslatedText('Enter Reset Code (OTP)'),
                  prefixIcon: const Icon(Icons.code),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  enabled: !isLoading,
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),

              // New Password
              TextField(
                controller: newPasswordController,
                obscureText: !showPassword,
                decoration: InputDecoration(
                  label: LiveTranslatedText('New Password'),
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      showPassword ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setState(() => showPassword = !showPassword),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  enabled: !isLoading,
                ),
              ),
              const SizedBox(height: 16),

              // Confirm Password
              TextField(
                controller: confirmPasswordController,
                obscureText: !showPassword,
                decoration: InputDecoration(
                  label: LiveTranslatedText('Confirm Password'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      showPassword ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setState(() => showPassword = !showPassword),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  enabled: !isLoading,
                ),
              ),
              const SizedBox(height: 24),

              // Reset Button
              ElevatedButton.icon(
                onPressed: isLoading ? null : resetPassword,
                icon: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: const LiveTranslatedText('Reset Password'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 12),

              // Request new OTP
              TextButton(
                onPressed: isLoading
                    ? null
                    : () => setState(() {
                        otpSent = false;
                        otpController.clear();
                        newPasswordController.clear();
                        confirmPasswordController.clear();
                        errorMessage = '';
                        successMessage = '';
                      }),
                child: const LiveTranslatedText('Request a new code?'),
              ),
            ],

            const SizedBox(height: 32),

            // Back to Login
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const LiveTranslatedText('Back to Login'),
            ),
          ],
        ),
      ),
    );
  }
}
