import 'live_translated_text.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'app_localizations.dart';
import 'visual_widgets.dart';
import 'language_provider.dart';
import 'guided_voice_service.dart';
import 'guided_field_controls.dart';
import 'session_management.dart';
import 'user_data_clear_service.dart';
import 'scoped_shared_preferences.dart';

/// Shared palette aligned with [DecentLoginPage] for visual consistency.
class _RC {
  static const navy = Color(0xFF0F2447);
  static const navyMid = Color(0xFF1B3A6B);
  static const navyBtn = Color(0xFF1E3A6E);
  static const teal = Color(0xFF2DD4BF);
  static const indigo = Color(0xFF4F46E5);
  static const lavender = Color(0xFFEEF0FF);
  static const fieldBg = Color(0xFFF7F9FE);
  static const fieldBorder = Color(0xFFE6EAF5);
  static const textDark = Color(0xFF0F172A);
  static const textMuted = Color(0xFF64748B);
  static const iconMuted = Color(0xFF94A3B8);
  static const pageBg = Color(0xFFE9EFFA);
  static const green = Color(0xFF16A34A);
}

/// NOTE: The previous version of this file was actually implemented as a
/// LOGIN form (it called POST /auth/login and never touched
/// POST /auth/register). That's why registration appeared to "succeed" for
/// already-registered emails (it was really just logging them in) and why
/// genuinely new emails never got created. This version calls the real
/// register endpoint and surfaces the backend's actual validation errors
/// (409 for duplicate email/username, 400 for missing email, etc.).
class DecentRegisterPage extends StatefulWidget {
  const DecentRegisterPage({super.key, this.initialEmail, this.initialName});

  final String? initialEmail;
  final String? initialName;

  @override
  State<DecentRegisterPage> createState() => _DecentRegisterPageState();
}

class _DecentRegisterPageState extends State<DecentRegisterPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController shopNameController = TextEditingController();

  bool isLoading = false;
  bool isPasswordVisible = false;
  String errorMessage = '';

  late AnimationController _cardController;
  late Animation<double> _cardScale;

  @override
  void initState() {
    super.initState();
    emailController.text = widget.initialEmail ?? '';
    usernameController.text = widget.initialName ?? '';
    _cardController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _cardScale = CurvedAnimation(
      parent: _cardController,
      curve: Curves.easeOutBack,
    );
    _cardController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        GuidedVoiceService.instance.speakStepIfGuided(
          'register',
          context.read<LanguageProvider>().locale.languageCode,
        ),
      );
    });
  }

  @override
  void dispose() {
    _cardController.dispose();
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    shopNameController.dispose();
    super.dispose();
  }

  /// Decode response map safely, handling both JSON and non-JSON responses
  Map<String, dynamic> _decodeResponseMap(http.Response response) {
    try {
      final data = json.decode(response.body);
      if (data is Map<String, dynamic>) {
        return data;
      }
      return {};
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Failed to decode response: $e');
      return {};
    }
  }

  Future<void> registerUser() async {
    final username = usernameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final shopName = shopNameController.text.trim();

    if (username.isEmpty || email.isEmpty || password.isEmpty) {
      setState(() => errorMessage = 'Please fill in all required fields');
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // This is the actual fix: call /auth/register with JSON data, not form data
      final response = await ApiClient.postJson('/auth/register', {
        'username': username,
        'email': email,
        'password': password,
        if (shopName.isNotEmpty) 'shop_name': shopName,
      });

      final data = _decodeResponseMap(response);

      if (response.statusCode == 200) {
        // Registration should establish the same durable session as login.
        // Older deployed backends may return only an access token, so retry the
        // just-created credentials against /auth/login to obtain refresh_token.
        var sessionData = Map<String, dynamic>.from(data);
        var token = sessionData['access_token']?.toString() ?? '';
        var refreshToken = sessionData['refresh_token']?.toString();
        var userId =
            int.tryParse(sessionData['user_id']?.toString() ?? '') ?? 0;

        if (token.isEmpty ||
            refreshToken == null ||
            refreshToken.isEmpty ||
            userId <= 0) {
          final loginResponse = await ApiClient.postJson(
            '/auth/login',
            ApiClient.buildOwnerLoginPayload(username, password),
          );
          final loginData = _decodeResponseMap(loginResponse);
          if (loginResponse.statusCode == 200) {
            sessionData = {...sessionData, ...loginData};
            token = loginData['access_token']?.toString().isNotEmpty == true
                ? loginData['access_token'].toString()
                : token;
            refreshToken =
                loginData['refresh_token']?.toString() ?? refreshToken;
            userId = ApiClient.extractUserIdFromJwtToken(
              token,
              responseData: loginData,
            );
          }
        }

        if (token.isEmpty || userId <= 0 || (refreshToken ?? '').isEmpty) {
          if (mounted) {
            setState(
              () => errorMessage =
                  'Account may have been created, but a persistent session could not be established. Please sign in with your new credentials.',
            );
          }
          return;
        }

        await UserDataClearService.clearAllUserData();
        await SessionManagementService.initializeSession(
          userId: userId,
          accessToken: token,
          refreshToken: refreshToken,
          userName: sessionData['username']?.toString() ?? username,
          userEmail: email,
          role: sessionData['role']?.toString() ?? 'OWNER',
        );
        await SessionManagementService.markIdentityVerified(
          userId: userId,
          role: 'OWNER',
        );

        // Apply this newly authenticated account's saved language before navigation.
        await context.read<LanguageProvider>().activateAccountLanguage();

        final prefs = await SharedPreferences.getInstance();
        if (shopName.isNotEmpty) {
          await prefs.setString('shop_name', shopName);
          await ScopedSharedPreferences.setString('shop_name', shopName);
        }

        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/dashboard');
      } else {
        // Surface the backend's real validation message, e.g.:
        // 409 "This email is already registered. Please login instead."
        // 409 "Username already registered. Please choose a different name."
        setState(
          () => errorMessage =
              data['detail']?.toString() ??
              data['message']?.toString() ??
              AppLocalizations.of(context).invalidCredentials,
        );
      }
    } catch (e) {
      setState(
        () => errorMessage =
            'Connection error: ${e.toString().replaceAll('Exception:', '').trim()}',
      );
    }

    if (mounted) setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final topInset = MediaQuery.of(context).padding.top;
    const headerHeight = 250.0;
    const overlap = 36.0;

    return BackendLoadingOverlay(
      isVisible: isLoading,
      title: l.translate('creatingAccount'),
      subtitle: l.translate('registeringShopSync'),
      icon: Icons.person_add_alt_rounded,
      accentColor: _RC.indigo,
      child: Scaffold(
        backgroundColor: _RC.pageBg,
        body: Stack(
          children: [
            // Navy hero backdrop — matches DecentLoginPage geometry.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topInset + headerHeight + overlap,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_RC.navy, _RC.navyMid, Color(0xFF0A1628)],
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (Navigator.of(context).canPop())
                              Material(
                                color: Colors.white.withValues(alpha: 0.14),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => Navigator.of(context).pop(),
                                  child: const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: Icon(
                                      Icons.arrow_back_ios_new_rounded,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            const _RegisterLanguageSelector(),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildHeader(l),
                        FadeTransition(
                          opacity: _cardScale,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.96,
                              end: 1.0,
                            ).animate(_cardScale),
                            child: _buildRegisterCard(l),
                          ),
                        ),
                        SizedBox(
                          height: 88,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Image.asset(
                                'assets/shop_bottom_left.png',
                                width: 132,
                                height: 82,
                                cacheWidth: 400,
                                cacheHeight: 250,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomLeft,
                                excludeFromSemantics: true,
                              ),
                              Image.asset(
                                'assets/bag_bottom_right.png',
                                width: 82,
                                height: 86,
                                cacheWidth: 250,
                                cacheHeight: 260,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomRight,
                                excludeFromSemantics: true,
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
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l) {
    return SizedBox(
      height: 250,
      child: Stack(
        children: [
          Positioned(
            left: 22,
            top: 14,
            right: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/shop_logo.png',
                      cacheWidth: 192,
                      cacheHeight: 192,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.storefront_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.inter(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                    children: const [
                      TextSpan(
                        text: 'RETAIL ',
                        style: TextStyle(color: Colors.white),
                      ),
                      TextSpan(
                        text: 'MIND',
                        style: TextStyle(color: _RC.teal),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                LiveTranslatedText(
                  'Smart Analytics & Billing Platform',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                LiveTranslatedText(
                  l.translate('growBusinessInLanguage'),
                  style: GoogleFonts.dancingScript(
                    fontSize: 20,
                    height: 1.15,
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 110,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: _RC.teal,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            bottom: 0,
            child: SizedBox(
              width: 150,
              height: 170,
              child: Image.asset(
                'assets/shop_keeper.png',
                cacheWidth: 400,
                cacheHeight: 454,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) => Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: Colors.white70,
                      size: 60,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecureBadge(AppLocalizations l, {required double width}) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _RC.fieldBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_user_rounded, color: _RC.green, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LiveTranslatedText(
                  l.translate('secureAndSafe'),
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _RC.navy,
                  ),
                ),
                LiveTranslatedText(
                  l.translate('dataProtected'),
                  style: GoogleFonts.inter(fontSize: 9, color: _RC.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidanceTile(AppLocalizations l, String langCode) {
    final voice = GuidedVoiceService.instance;
    return Material(
      color: _RC.lavender,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => voice.isSpeaking
            ? voice.stop()
            : voice.speakStep('register', langCode),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(
                Icons.record_voice_over_rounded,
                color: _RC.indigo,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiveTranslatedText(
                      l.translate('listenRegisterGuidance'),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _RC.indigo,
                      ),
                    ),
                    LiveTranslatedText(
                      l.translate('voiceInstructionsLanguage'),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: voice,
                builder: (context, _) {
                  if (voice.isStarting) {
                    return const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _RC.indigo,
                      ),
                    );
                  }
                  return IconButton(
                    tooltip: l.translate(
                      voice.isSpeaking
                          ? 'stopVoiceGuidance'
                          : 'playVoiceGuidance',
                    ),
                    onPressed: voice.isSpeaking
                        ? voice.stop
                        : () => voice.speakStep('register', langCode),
                    icon: Icon(
                      voice.isSpeaking
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_fill_rounded,
                      color: _RC.indigo,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterCard(AppLocalizations l) {
    final languageProvider = context.watch<LanguageProvider>();
    final guidedModeEnabled = languageProvider.isGuidedModeEnabled;
    final langCode = languageProvider.locale.languageCode;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _RC.navy.withValues(alpha: 0.14),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 460;
              final badgeWidth = compact
                  ? constraints.maxWidth
                  : (constraints.maxWidth * 0.42).clamp(170.0, 190.0);
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LiveTranslatedText(
                    l.createAccount,
                    style: GoogleFonts.inter(
                      color: _RC.navy,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  LiveTranslatedText(
                    l.enterCredentials,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF334155),
                      fontSize: 13.5,
                      height: 1.3,
                    ),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    const SizedBox(height: 12),
                    _buildSecureBadge(l, width: badgeWidth),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: _buildSecureBadge(l, width: badgeWidth),
                  ),
                ],
              );
            },
          ),
          if (guidedModeEnabled) ...[
            const SizedBox(height: 16),
            _buildGuidanceTile(l, langCode),
          ],
          if (widget.initialEmail?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Color(0xFF059669),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LiveTranslatedText(
                      'Google profile selected. Confirm your name and email, then set a password to create your account.',
                      style: GoogleFonts.inter(
                        color: const Color(0xFF065F46),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (errorMessage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFEF4444),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LiveTranslatedText(
                      errorMessage,
                      style: GoogleFonts.inter(
                        color: const Color(0xFFDC2626),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _fieldShell(
            TextField(
              controller: usernameController,
              enabled: !isLoading,
              style: GoogleFonts.inter(color: _RC.textDark, fontSize: 14.5),
              decoration: _fieldDecoration(
                hint: l.translate('chooseUsername'),
                icon: Icons.person_outline_rounded,
                controller: usernameController,
                step: 'usernameField',
                langCode: langCode,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _fieldShell(
            TextField(
              controller: shopNameController,
              enabled: !isLoading,
              style: GoogleFonts.inter(color: _RC.textDark, fontSize: 14.5),
              decoration: _fieldDecoration(
                hint: '${l.shopName} (${l.translate('optional')})',
                icon: Icons.storefront_outlined,
                controller: shopNameController,
                step: 'shopNameField',
                langCode: langCode,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _fieldShell(
            TextField(
              controller: emailController,
              enabled: !isLoading,
              keyboardType: TextInputType.emailAddress,
              style: GoogleFonts.inter(color: _RC.textDark, fontSize: 14.5),
              decoration: _fieldDecoration(
                hint: l.email,
                icon: Icons.mail_outline_rounded,
                controller: emailController,
                step: 'emailField',
                langCode: langCode,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _fieldShell(
            TextField(
              controller: passwordController,
              enabled: !isLoading,
              obscureText: !isPasswordVisible,
              style: GoogleFonts.inter(color: _RC.textDark, fontSize: 14.5),
              decoration: _fieldDecoration(
                hint: l.password,
                icon: Icons.lock_outline_rounded,
                controller: passwordController,
                step: 'passwordField',
                langCode: langCode,
                suffixMinWidth: 144,
                suffixIcon: IconButton(
                  icon: Icon(
                    isPasswordVisible
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: _RC.textMuted,
                    size: 20,
                  ),
                  onPressed: isLoading
                      ? null
                      : () => setState(
                          () => isPasswordVisible = !isPasswordVisible,
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: isLoading ? null : registerUser,
              style: ElevatedButton.styleFrom(
                backgroundColor: _RC.navyBtn,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _RC.navyBtn.withValues(alpha: 0.7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: isLoading
                  ? const InfinityLoader(color: Colors.white, size: 28)
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        LiveTranslatedText(
                          l.createAccount,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          Material(
            color: _RC.lavender.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: isLoading
                  ? null
                  : () {
                      final nav = Navigator.of(context);
                      if (nav.canPop()) {
                        nav.pop();
                      } else {
                        nav.pushReplacementNamed('/login');
                      }
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.login_rounded,
                      color: _RC.indigo,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          text: l.translate('alreadyHaveAccount'),
                          style: GoogleFonts.inter(
                            color: const Color(0xFF334155),
                            fontSize: 13,
                          ),
                          children: [
                            const TextSpan(text: ' '),
                            TextSpan(
                              text: l.signIn,
                              style: GoogleFonts.inter(
                                color: _RC.indigo,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: _RC.indigo),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldShell(Widget child) {
    return Container(
      decoration: BoxDecoration(
        color: _RC.fieldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _RC.fieldBorder),
      ),
      child: child,
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required String step,
    required String langCode,
    Widget? suffixIcon,
    double? suffixMinWidth,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(color: _RC.iconMuted, fontSize: 14),
      border: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      prefixIcon: Icon(icon, color: _RC.textMuted, size: 21),
      suffixIcon: GuidedFieldControls(
        step: step,
        controller: controller,
        languageCode: langCode,
        trailing: suffixIcon,
      ),
      suffixIconConstraints: suffixMinWidth != null
          ? BoxConstraints(minWidth: suffixMinWidth)
          : null,
    );
  }
}

class _RegisterLanguageSelector extends StatelessWidget {
  const _RegisterLanguageSelector();

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final currentCode = languageProvider.locale.languageCode;
    final current = LanguageProvider.languages.firstWhere(
      (l) => l['code'] == currentCode,
      orElse: () => LanguageProvider.languages.first,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _RC.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: _RC.navy.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: PopupMenuButton<String>(
        onSelected: (code) => languageProvider.setLanguage(code),
        color: Colors.white,
        itemBuilder: (context) => LanguageProvider.languages
            .map(
              (lang) => PopupMenuItem<String>(
                value: lang['code']!,
                child: Row(
                  children: [
                    LiveTranslatedText(
                      lang['nativeName']!,
                      style: const TextStyle(color: _RC.textDark),
                    ),
                    const SizedBox(width: 6),
                    if (lang['code'] == currentCode)
                      const Icon(Icons.check, size: 16, color: _RC.indigo),
                  ],
                ),
              ),
            )
            .toList(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.language_rounded, size: 20, color: _RC.navy),
              const SizedBox(width: 8),
              LiveTranslatedText(
                AppLocalizations.of(context).language,
                style: GoogleFonts.inter(
                  color: _RC.navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              LiveTranslatedText(
                current['nativeName']!,
                style: GoogleFonts.inter(color: _RC.textMuted, fontSize: 12),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _RC.navy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
