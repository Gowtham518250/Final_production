import '../../live_translated_text.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_client.dart';
import '../../app_localizations.dart';
import '../../language_provider.dart';
import '../../secure_token_storage.dart';
import '../../session_logout_service.dart';
import 'customer_marketplace_page.dart';

class CustomerLoginPage extends StatefulWidget {
  const CustomerLoginPage({super.key});

  @override
  State<CustomerLoginPage> createState() => _CustomerLoginPageState();
}

class _CustomerLoginPageState extends State<CustomerLoginPage> {
  bool _isLogin = true;
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _submit() async {
    setState(() => _isLoading = true);

    try {
      final endpoint = _isLogin
          ? '/store/customer/login'
          : '/store/customer/register';

      final body = _isLogin
          ? {
              'email': _emailController.text.trim(),
              'password': _passwordController.text,
            }
          : {
              'name': _nameController.text.trim(),
              'email': _emailController.text.trim(),
              'phone': _phoneController.text.trim(),
              'password': _passwordController.text,
            };

      // Both use JSON payload
      final response = await ApiClient.postJson(endpoint, body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        if (_isLogin) {
          final tokenValue = data['access_token'] ?? data['token'];
          final refreshTokenValue = data['refresh_token'];
          final customerId = int.tryParse(
            data['customer_id']?.toString() ?? '',
          );
          if (tokenValue == null ||
              tokenValue.toString().trim().isEmpty ||
              customerId == null ||
              customerId <= 0) {
            throw Exception(
              AppLocalizations.of(
                context,
              ).translate('customerLoginInvalidSession'),
            );
          }

          // Switch through the shared isolation path before saving the
          // customer credentials. This clears owner tokens/preferences without
          // deleting other users' scoped offline business data.
          await SessionLogoutService.enterCustomerMode(
            customerName: (data['name'] ?? data['user_name'] ?? '').toString(),
            customerPhone: (data['phone'] ?? _phoneController.text).toString(),
          );

          // Keep customer credentials separate from the owner's JWT. Offline
          // customer orders are synced later by SyncService, so they must use
          // the customer role token when calling /store/order.
          await SecureTokenStorage.saveUserId(customerId);
          await SecureTokenStorage.saveCustomerToken(tokenValue.toString());

          final prefs = await SharedPreferences.getInstance();
          // Keep legacy values for older screens, but also set the canonical
          // role/profile keys consumed by cart and background listeners.
          await prefs.setString('auth_token', tokenValue.toString());
          // Older customer dashboard/profile widgets still read this key.
          await prefs.setString('customer_token', tokenValue.toString());
          if (refreshTokenValue != null) {
            await prefs.setString(
              'refresh_token',
              refreshTokenValue.toString(),
            );
          }
          await prefs.setString('user_id', customerId.toString());
          await prefs.setString('customer_id', customerId.toString());
          await prefs.setString('role', 'customer');
          await prefs.setString('user_type', 'CUSTOMER');
          await prefs.setString('user_role', 'CUSTOMER');
          // Bind the pre-login locale to this customer so a shared device
          // restores this customer's language choice on the next app launch.
          await LanguageProvider.persistCurrentLanguageForAccount();
          // Restore this customer's own language rather than the previous
          // owner's device-level language on shared devices.
          await context.read<LanguageProvider>().activateAccountLanguage();
          await prefs.setString(
            'user_name',
            data['name'] ?? data['user_name'] ?? '',
          );
          await prefs.setString(
            'customer_name',
            data['name'] ?? data['user_name'] ?? '',
          );
          await prefs.setString(
            'user_email',
            data['email'] ?? _emailController.text.trim(),
          );
          await prefs.setString(
            'customer_email',
            data['email'] ?? _emailController.text.trim(),
          );
          if (data['phone'] != null) {
            await prefs.setString('customer_phone', data['phone'].toString());
          }

          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => const CustomerMarketplacePage(),
              ),
            );
          }
        } else {
          // Registered successfully, now login
          setState(() => _isLogin = true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: LiveTranslatedText(
                AppLocalizations.of(
                  context,
                ).translate('registrationSuccessLogin'),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        throw Exception(
          json.decode(response.body)['detail'] ??
              AppLocalizations.of(context).translate('authenticationFailed'),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              e.toString().replaceAll('Exception: ', ''),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showForgotPasswordFlow() async {
    final l = AppLocalizations.of(context);
    final emailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final email = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: LiveTranslatedText(l.translate('resetCustomerPassword')),
        content: TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          autofocus: true,
          decoration: InputDecoration(labelText: l.translate('accountEmail')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: LiveTranslatedText(l.translate('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              emailController.text.trim().toLowerCase(),
            ),
            child: LiveTranslatedText(l.translate('sendOtp')),
          ),
        ],
      ),
    );
    emailController.dispose();
    if (email == null || email.isEmpty || !mounted) return;

    try {
      final request = await ApiClient.postJson(
        '/store/customer/request-password-reset-otp',
        {'email': email},
      );
      final requestBody = json.decode(request.body);
      if (request.statusCode != 200 ||
          requestBody is! Map ||
          requestBody['success'] != true) {
        throw Exception(
          requestBody is Map
              ? (requestBody['detail'] ??
                        requestBody['message'] ??
                        'If this account exists, a reset code may be sent. Please check your email.')
                    .toString()
              : 'Unable to request a password reset right now.',
        );
      }

      final otpController = TextEditingController();
      final otp = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: LiveTranslatedText(l.translate('enterVerificationCode')),
          content: TextField(
            controller: otpController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l.translate('otpSixDigits'),
              counterText: '',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: LiveTranslatedText(l.translate('cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, otpController.text.trim()),
              child: LiveTranslatedText(l.translate('verify')),
            ),
          ],
        ),
      );
      otpController.dispose();
      if (otp == null || !mounted) return;
      if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
        throw Exception(l.translate('enterOtpPrompt'));
      }

      final verification = await ApiClient.postJson(
        '/store/customer/verify-password-reset-otp',
        {'email': email, 'otp': otp},
      );
      final verificationBody = json.decode(verification.body);
      if (verification.statusCode != 200 ||
          verificationBody is! Map ||
          verificationBody['reset_token'] == null) {
        throw Exception(
          verificationBody is Map
              ? (verificationBody['detail'] ?? l.translate('invalidExpiredOtp'))
                    .toString()
              : l.translate('otpUnavailable'),
        );
      }

      final passwordController = TextEditingController();
      final newPassword = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: LiveTranslatedText(l.translate('chooseNewPassword')),
          content: TextField(
            controller: passwordController,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l.translate('newPasswordAtLeast8'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: LiveTranslatedText(l.translate('cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, passwordController.text),
              child: LiveTranslatedText(l.translate('updatePassword')),
            ),
          ],
        ),
      );
      passwordController.dispose();
      if (newPassword == null || !mounted) return;
      if (newPassword.length < 8) {
        throw Exception(l.translate('passwordMinLength'));
      }

      final reset = await ApiClient.postJson('/store/customer/reset-password', {
        'reset_token': verificationBody['reset_token'].toString(),
        'new_password': newPassword,
      });
      final resetBody = json.decode(reset.body);
      if (reset.statusCode != 200 ||
          resetBody is! Map ||
          resetBody['success'] == false) {
        throw Exception(
          resetBody is Map
              ? (resetBody['detail'] ?? l.translate('passwordResetFailed'))
                    .toString()
              : l.translate('passwordResetFailed'),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(l.translate('passwordUpdatedLogin')),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              e.toString().replaceFirst('Exception: ', ''),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? const Color(0xFF0A1220) : const Color(0xFFE9EFFA);
    final cardColor = isDark ? const Color(0xFF131D31) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0E1729) : const Color(0xFFF7F9FE);
    final fieldBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE6EAF5);
    final headingColor = isDark ? Colors.white : const Color(0xFF0F2447);
    final mutedColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: pageBg,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 230,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0F2447),
                    Color(0xFF1B3A6B),
                    Color(0xFF0A1628),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: const Icon(
                          Icons.shopping_bag_rounded,
                          size: 36,
                          color: Color(0xFF2DD4BF),
                        ),
                      ),
                      const SizedBox(height: 14),
                      LiveTranslatedText(
                        'Retail Mind Market',
                        style: GoogleFonts.poppins(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      LiveTranslatedText(
                        _isLogin
                            ? l.translate('welcomeBackShopper')
                            : l.translate('createYourAccount'),
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: fieldBorder),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF0F2447,
                              ).withValues(alpha: isDark ? 0.35 : 0.12),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LiveTranslatedText(
                              _isLogin ? l.login : l.register,
                              style: GoogleFonts.inter(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: headingColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (!_isLogin) ...[
                              TextField(
                                controller: _nameController,
                                style: TextStyle(color: headingColor),
                                decoration: InputDecoration(
                                  labelText: l.fullName,
                                  filled: true,
                                  fillColor: fieldBg,
                                  prefixIcon: Icon(
                                    Icons.person_outline,
                                    color: mutedColor,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: fieldBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: fieldBorder),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF4F46E5),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                style: TextStyle(color: headingColor),
                                decoration: InputDecoration(
                                  labelText: l.translate('phoneTenDigits'),
                                  filled: true,
                                  fillColor: fieldBg,
                                  prefixIcon: Icon(
                                    Icons.phone_outlined,
                                    color: mutedColor,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: fieldBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: fieldBorder),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF4F46E5),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              style: TextStyle(color: headingColor),
                              decoration: InputDecoration(
                                labelText: l.emailAddress,
                                filled: true,
                                fillColor: fieldBg,
                                prefixIcon: Icon(
                                  Icons.email_outlined,
                                  color: mutedColor,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: fieldBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: fieldBorder),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: Color(0xFF4F46E5),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              obscureText: true,
                              style: TextStyle(color: headingColor),
                              decoration: InputDecoration(
                                labelText: l.password,
                                filled: true,
                                fillColor: fieldBg,
                                prefixIcon: Icon(
                                  Icons.lock_outline,
                                  color: mutedColor,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: fieldBorder),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: fieldBorder),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: Color(0xFF4F46E5),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            if (_isLogin)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : _showForgotPasswordFlow,
                                  child: LiveTranslatedText(
                                    l.forgotPassword,
                                    style: const TextStyle(
                                      color: Color(0xFF4F46E5),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const SizedBox(height: 16),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 52,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E3A6E),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: _isLoading ? null : _submit,
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: Colors.white,
                                        ),
                                      )
                                    : LiveTranslatedText(
                                        _isLogin ? l.login : l.register,
                                        style: GoogleFonts.inter(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _isLogin = !_isLogin),
                              child: LiveTranslatedText(
                                _isLogin
                                    ? l.translate('needAccountRegister')
                                    : l.translate('alreadyHaveAccountLogin'),
                                style: const TextStyle(
                                  color: Color(0xFF4F46E5),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: LiveTranslatedText(
                                l.translate('backToHome'),
                                style: TextStyle(color: mutedColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
