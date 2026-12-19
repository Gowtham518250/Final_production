import 'live_translated_text.dart';
import 'app_localizations.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'otp_service.dart';
import 'theme/retail_tokens.dart';
import 'widgets/app_pressable.dart';
import 'widgets/otp_code_input.dart';
import 'scoped_shared_preferences.dart';
import 'security_service.dart';
import 'session_management.dart';
import 'language_provider.dart';
import 'guided_voice_service.dart';
import 'guided_field_controls.dart';
import 'guided_dictation_overlay.dart';
import 'worker_verification_policy.dart';

class RoleSelectionPage extends StatefulWidget {
  final String email;
  const RoleSelectionPage({super.key, required this.email});

  @override
  State<RoleSelectionPage> createState() => _RoleSelectionPageState();
}

class _RoleSelectionPageState extends State<RoleSelectionPage>
    with TickerProviderStateMixin {
  late AnimationController _mainController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;

  bool _isVerifying = false;
  bool _sendingOTP = false;
  bool _ownerEmailLoading = true;
  bool _ownerEmailMissing = false;
  bool _isStaffLoading = false;
  late String _ownerEmail;
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();
  String? _error;
  int _failedAttempts = 0;

  @override
  void initState() {
    super.initState();
    _ownerEmail = widget.email.trim();
    _loadOwnerEmail();
    _mainController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _mainController,
      curve: Curves.easeOut,
    );
    _slideAnimation = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(parent: _mainController, curve: Curves.easeOutCubic),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _mainController.value = 1.0;
      } else {
        _mainController.forward();
      }
      unawaited(
        GuidedVoiceService.instance.speakStepIfGuided(
          'roleSelection',
          context.read<LanguageProvider>().locale.languageCode,
        ),
      );
    });
  }

  Future<void> _loadOwnerEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_ownerEmail.isEmpty) {
        _ownerEmail =
            [
                  prefs.getString('user_email'),
                  prefs.getString('email'),
                  prefs.getString('owner_email'),
                ]
                .map((value) => value?.trim() ?? '')
                .firstWhere((value) => value.isNotEmpty, orElse: () => '');
      }

      if (_ownerEmail.isNotEmpty) {
        await prefs.setString('user_email', _ownerEmail);
      }

      if (!mounted) return;
      setState(() {
        _ownerEmailLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _ownerEmailLoading = false;
        _ownerEmailMissing = true;
        _error = 'Unable to load owner email. Please log in again.';
      });
    }
  }

  @override
  void dispose() {
    _mainController.dispose();
    _otpController.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  Future<void> _selectStaff() async {
    // Prevent staff selection if owner OTP is in progress
    if (_sendingOTP || _isVerifying) {
      return;
    }

    setState(() {
      _isStaffLoading = true;
      _error = null;
    });

    try {
      final scopedPrefs = await SharedPreferences.getInstance();
      final userId =
          scopedPrefs.getInt('user_id') ?? scopedPrefs.getInt('userId') ?? 0;
      if (userId <= 0) {
        if (mounted) {
          setState(
            () => _error = 'Owner session is missing. Please log in again.',
          );
        }
        return;
      }

      final roster = await WorkerVerificationPolicy.loadRoster(userId: userId);
      final allWorkers = roster.workers ?? const <Map<String, dynamic>>[];
      final workers = allWorkers
          .where(WorkerVerificationPolicy.isActiveWorker)
          .toList(growable: false);

      if (workers.isEmpty) {
        if (!mounted) return;
        final title = roster.isAuthoritative
            ? 'No Active Staff Accounts'
            : 'Unable to Verify Staff Roster';
        final message = roster.isAuthoritative
            ? 'No active worker with a staff account is configured for this shop.'
            : 'Retail Mind could not confirm the current worker list. Connect to the internet and try again.';
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: LiveTranslatedText(title),
            content: LiveTranslatedText(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const LiveTranslatedText('OK'),
              ),
            ],
          ),
        );
        return;
      }

      final tokens = context.tokens;
      final controller = TextEditingController();
      try {
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) {
            final dialogTokens = ctx.tokens;
            return AlertDialog(
              backgroundColor: dialogTokens.surfaceCard,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: dialogTokens.borderSubtle),
              ),
              title: LiveTranslatedText(
                'Staff Login',
                style: GoogleFonts.poppins(
                  color: dialogTokens.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiveTranslatedText(
                    'Enter your 4-digit Staff PIN',
                    style: GoogleFonts.poppins(color: dialogTokens.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: dialogTokens.textPrimary,
                      fontSize: 28,
                      letterSpacing: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      suffixIcon: GuidedFieldControls(
                        step: 'staffPinField',
                        controller: controller,
                        languageCode: context
                            .read<LanguageProvider>()
                            .locale
                            .languageCode,
                        color: dialogTokens.textSecondary,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          RetailTokens.radiusField,
                        ),
                        borderSide: BorderSide(color: dialogTokens.borderStrong),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          RetailTokens.radiusField,
                        ),
                        borderSide: BorderSide(color: dialogTokens.borderStrong),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          RetailTokens.radiusField,
                        ),
                        borderSide: BorderSide(
                          color: dialogTokens.brandPrimary,
                          width: 1.8,
                        ),
                      ),
                      filled: true,
                      fillColor: dialogTokens.surfaceField,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: LiveTranslatedText(
                    'CANCEL',
                    style: TextStyle(color: dialogTokens.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dialogTokens.brandPrimary,
                    foregroundColor: dialogTokens.textInverse,
                  ),
                  child: const LiveTranslatedText('LOGIN'),
                ),
              ],
            );
          },
        );

        if (!mounted || result == null || result.length != 4) return;

        // PINs are never included in the public worker roster or cached locally.
        // Verify against the authenticated owner's shop on the backend instead.
        final verification = await WorkerVerificationPolicy.verifyPin(
          pin: result,
        );
        if (!mounted) return;

        final matchedWorker = verification.worker;
        if (matchedWorker == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: LiveTranslatedText(
                verification.message.isEmpty
                    ? 'Unable to verify Staff PIN. Please try again.'
                    : verification.message,
              ),
              backgroundColor: tokens.statusDanger,
            ),
          );
          return;
        }

        await ScopedSharedPreferences.setBool('is_staff_mode', true);
        await ScopedSharedPreferences.setString(
          'active_staff_name',
          matchedWorker['name']?.toString() ?? 'Staff',
        );
        if (matchedWorker['id'] != null) {
          await ScopedSharedPreferences.setString(
            'active_staff_worker_id',
            matchedWorker['id'].toString(),
          );
        }

        // Save verification for this user and role so app restarts do not
        // repeat the staff PIN flow. A new login clears this verification state.
        await SessionManagementService.markIdentityVerified(
          userId: userId,
          role: 'STAFF',
        );

        // Never change the account role here. Staff Mode is a scoped UI mode
        // inside the owner's account, not a different authenticated account.
        if (mounted) Navigator.pushReplacementNamed(context, '/dashboard');
      } finally {
        controller.dispose();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isStaffLoading = false;
        });
      }
    }
  }

  Future<void> _startOwnerVerification() async {
    // Prevent owner verification if staff loading is in progress
    if (_isStaffLoading) {
      return;
    }

    // Check if biometric is available and enabled
    final bool biometricAvailable =
        await SecurityService.isBiometricHardwareAvailable();
    final bool biometricEnabled = await SecurityService.isBiometricEnabled();

    if (!mounted) return;

    // If biometric is available and enabled, show dialog with biometric option
    if (biometricAvailable && biometricEnabled) {
      _showOwnerAuthMethodDialog();
      return;
    }

    // Otherwise proceed with OTP verification
    _proceedWithOTPVerification();
  }

  void _showOwnerAuthMethodDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final dialogTokens = ctx.tokens;
        return AlertDialog(
          backgroundColor: dialogTokens.surfaceCard,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: dialogTokens.borderSubtle),
          ),
          title: LiveTranslatedText(
            'Owner Authentication',
            style: GoogleFonts.poppins(
              color: dialogTokens.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: LiveTranslatedText(
            'How would you like to verify your identity?',
            style: GoogleFonts.poppins(
              color: dialogTokens.textSecondary,
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _proceedWithOTPVerification();
              },
              child: LiveTranslatedText(
                'Email OTP',
                style: GoogleFonts.poppins(
                  color: dialogTokens.brandPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _authenticateWithBiometric();
              },
              icon: const Icon(Icons.fingerprint_rounded),
              label: const LiveTranslatedText('Biometric'),
              style: ElevatedButton.styleFrom(
                backgroundColor: dialogTokens.brandPrimary,
                foregroundColor: dialogTokens.textInverse,
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _authenticateWithBiometric() async {
    try {
      final bool authenticated =
          await SecurityService.authenticateBiometrically(
            reason: 'Verify your identity to access Owner Dashboard',
          );

      if (!mounted) return;

      if (authenticated) {
        // Biometric successful, set owner mode and navigate to dashboard
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_role', 'OWNER');
        await ScopedSharedPreferences.setBool('is_staff_mode', false);
        final verifiedUserId =
            prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
        await SessionManagementService.markIdentityVerified(
          userId: verifiedUserId,
          role: 'OWNER',
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 12),
                LiveTranslatedText(
                  '✓ Welcome back, Owner!',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 2),
          ),
        );

        if (mounted) {
          await Future.delayed(const Duration(milliseconds: 800));
          Navigator.pushReplacementNamed(context, '/dashboard');
        }
      } else {
        // Biometric failed, show error and offer OTP as fallback
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: LiveTranslatedText(
                'Biometric verification failed. Using Email OTP instead.',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              duration: const Duration(seconds: 3),
            ),
          );

          await Future.delayed(const Duration(milliseconds: 1500));
          _proceedWithOTPVerification();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(
              'Biometric error: $e. Using Email OTP instead.',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 3),
          ),
        );

        await Future.delayed(const Duration(milliseconds: 1500));
        _proceedWithOTPVerification();
      }
    }
  }

  Future<void> _proceedWithOTPVerification() async {
    if (_ownerEmailLoading) return;
    if (_ownerEmail.isEmpty) {
      setState(() {
        _ownerEmailMissing = true;
        _error = 'Owner email is missing. Please log in again.';
      });
      return;
    }

    setState(() {
      _sendingOTP = true;
      _error = null;
    });

    final result = await OTPService.sendOwnerVerificationOTP(
      _ownerEmail,
      title: '🔐 Identity Verification',
      bodyText:
          'To access the Owner Dashboard and financial analytics, please use the 6-digit OTP below.',
    );

    if (!mounted) return;

    if (result['success']) {
      setState(() {
        _isVerifying = true;
        _sendingOTP = false;
      });
      _otpFocusNode.requestFocus();
      unawaited(
        GuidedVoiceService.instance.speakStepIfGuided(
          'ownerOtp',
          context.read<LanguageProvider>().locale.languageCode,
        ),
      );
      // Success Snackbar - confirm the dispatch!
      final tokens = context.tokens;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                Icons.mark_email_read_rounded,
                color: tokens.textInverse,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LiveTranslatedText(
                  'Verification PIN dispatched! Please check $_ownerEmail',
                  style: GoogleFonts.poppins(
                    color: tokens.textInverse,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: tokens.brandPrimary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } else {
      setState(() {
        _sendingOTP = false;
        _error = result['message'] ?? 'Failed to send verification PIN';
      });
    }
  }

  Future<void> _verifyOTP() async {
    if (_otpController.text.length != 6) {
      setState(() => _error = 'Please enter 6-digit PIN');
      return;
    }

    setState(() => _sendingOTP = true);

    final result = await OTPService.verifyOwnerVerificationOTP(
      _ownerEmail,
      _otpController.text,
    );

    if (!mounted) return;

    if (result['success']) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_role', 'OWNER');
      await ScopedSharedPreferences.setBool('is_staff_mode', false);
      final verifiedUserId =
          prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
      await SessionManagementService.markIdentityVerified(
        userId: verifiedUserId,
        role: 'OWNER',
      );
      if (!mounted) return;
      if (await SecurityService.shouldShowOwnerBiometricGate()) {
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/owner-biometric-register');
      } else {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } else {
      _failedAttempts++;
      if (_failedAttempts >= 3) {
        if (!mounted) return;
        setState(() {
          _sendingOTP = false;
          _isVerifying = false;
          _error =
              'Too many invalid attempts. Owner verification was cancelled. Please request a new OTP.';
        });
      } else {
        setState(() {
          _sendingOTP = false;
          _error =
              'Invalid PIN. ${_failedAttempts == 2 ? "Final attempt." : "Try again."}';
        });
      }
    }
  }

  void _returnToLogin() {
    // Verification is an authentication gate. Return to login instead of
    // popping into a potentially protected page or leaving the gate blank.
    unawaited(GuidedVoiceService.instance.stop());
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final viewportSize = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    final heroBandHeight = (viewportSize.height * 0.36).clamp(240.0, 340.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: tokens.surfaceCanvas,
        body: Stack(
          children: [
            // Layered slate canvas with a deep navy hero band and subtle radial
            // depth so wide desktop/web and mobile viewports match Retail Mind.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.55),
                    radius: 1.15,
                    colors: [
                      tokens.brandTint.withValues(alpha: isDark ? 0.25 : 0.45),
                      tokens.surfaceCanvas,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: heroBandHeight + safePadding.top,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      tokens.heroNavyStart,
                      tokens.heroNavyMid,
                      tokens.heroNavyEnd,
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(RetailTokens.radiusHero + 8),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -48,
                      right: -36,
                      child: Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.brandAccentTeal.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 18,
                      left: -42,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.brandPrimary.withValues(alpha: 0.16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 68, 20, 28),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: AnimatedBuilder(
                      animation: _slideAnimation,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, _slideAnimation.value),
                        child: child,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
                          decoration: BoxDecoration(
                            color: tokens.surfaceCard,
                            borderRadius: BorderRadius.circular(
                              RetailTokens.radiusHero,
                            ),
                            border: Border.all(color: tokens.borderSubtle),
                            boxShadow: [
                              BoxShadow(
                                color: tokens.heroNavyEnd.withValues(
                                  alpha: isDark ? 0.45 : 0.12,
                                ),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Hero(
                                tag: 'app_logo',
                                child: Container(
                                  width: 84,
                                  height: 84,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: tokens.brandTint,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: tokens.borderSubtle,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: Image.asset(
                                      'assets/icon.png',
                                      width: 76,
                                      height: 76,
                                      cacheWidth: 224,
                                      cacheHeight: 224,
                                      fit: BoxFit.cover,
                                      excludeFromSemantics: true,
                                      errorBuilder: (c, e, s) => Icon(
                                        Icons.shield_rounded,
                                        size: 48,
                                        color: tokens.brandPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              LiveTranslatedText(
                                'Identity Verification',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  color: tokens.textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 6),
                              LiveTranslatedText(
                                'Are you the Owner or a Staff Member?',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  color: tokens.textSecondary,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 14),
                              AppPressable(
                                onPressed: () async {
                                  final voice = GuidedVoiceService.instance;
                                  if (voice.isSpeaking) {
                                    await voice.stop();
                                  } else {
                                    await voice.speakStep(
                                      _isVerifying
                                          ? 'ownerOtp'
                                          : 'roleSelection',
                                      context
                                          .read<LanguageProvider>()
                                          .locale
                                          .languageCode,
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(999),
                                semanticLabel: AppLocalizations.of(
                                  context,
                                ).translate('Listen to this page'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.brandTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: tokens.brandPrimary.withValues(
                                        alpha: 0.28,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.volume_up_rounded,
                                        size: 18,
                                        color: tokens.brandPrimary,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: LiveTranslatedText(
                                          'Listen to this page',
                                          style: GoogleFonts.poppins(
                                            color: tokens.brandPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              if (!_isVerifying)
                                _buildRoleSelection(tokens)
                              else
                                _buildOTPInput(tokens),
                              if (_error != null) ...[
                                const SizedBox(height: 16),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.statusDangerBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: tokens.statusDanger.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: LiveTranslatedText(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: tokens.statusDanger,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              if (_ownerEmailMissing) ...[
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pushNamedAndRemoveUntil(
                                        context,
                                        '/login',
                                        (_) => false,
                                      ),
                                  child: LiveTranslatedText(
                                    'Login Again',
                                    style: TextStyle(
                                      color: tokens.brandPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Keep a high-contrast back-to-login control above the scrollable content.
            Positioned(
              top: 10,
              left: 14,
              child: SafeArea(
                child: AppPressable(
                  onPressed: _returnToLogin,
                  borderRadius: BorderRadius.circular(14),
                  semanticLabel: 'Back to Login',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: tokens.textInverse,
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

  Widget _buildRoleSelection(RetailTokens tokens) {
    final localizations = AppLocalizations.of(context);
    return Column(
      children: [
        _RoleCard(
          title: localizations.translate('ownerRoleCardTitle'),
          subtitle: localizations.translate('ownerRoleCardSubtitle'),
          imagePath: 'assets/owner.png',
          accentColor: tokens.brandPrimary,
          onTap: (_sendingOTP || _isVerifying || _isStaffLoading || _ownerEmailLoading)
              ? null
              : _startOwnerVerification,
          isLoading: _sendingOTP || _ownerEmailLoading,
        ),
        const SizedBox(height: 14),
        _RoleCard(
          title: localizations.translate('staffRoleCardTitle'),
          subtitle: localizations.translate('staffRoleCardSubtitle'),
          imagePath: 'assets/worker.png',
          accentColor: tokens.brandAccentTeal,
          onTap: (_sendingOTP || _isVerifying || _isStaffLoading)
              ? null
              : _selectStaff,
          isLoading: _isStaffLoading,
        ),
      ],
    );
  }

  Widget _buildOTPInput(RetailTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tokens.brandTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.mail_outline_rounded,
              color: tokens.brandPrimary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          LiveTranslatedText(
            'Check your Email',
            style: GoogleFonts.poppins(
              color: tokens.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          LiveTranslatedText(
            'We sent a 6-digit PIN to $_ownerEmail',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: tokens.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: GuidedDictationExclusion(
                  child: OtpCodeInput(
                    controller: _otpController,
                    focusNode: _otpFocusNode,
                    textColor: tokens.textPrimary,
                    fillColor: tokens.surfaceField,
                    borderColor: tokens.borderStrong,
                    focusedBorderColor: tokens.brandPrimary,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GuidedFieldControls(
                step: 'otpField',
                controller: _otpController,
                languageCode: context
                    .read<LanguageProvider>()
                    .locale
                    .languageCode,
                color: tokens.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 20),
          AppPrimaryButton(
            label: const LiveTranslatedText('Verify PIN'),
            onPressed: _sendingOTP ? null : _verifyOTP,
            isLoading: _sendingOTP,
            backgroundColor: tokens.brandNavyCta,
            foregroundColor: tokens.textInverse,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => setState(() => _isVerifying = false),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: LiveTranslatedText(
              'Go Back',
              style: TextStyle(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? imagePath;
  final Color accentColor;
  final VoidCallback? onTap;
  final bool isLoading;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    this.imagePath,
    required this.accentColor,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AppPressable(
      onPressed: onTap,
      enabled: onTap != null,
      borderRadius: BorderRadius.circular(18),
      semanticLabel: '$title. $subtitle',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.25),
                ),
              ),
              child: isLoading
                  ? Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: accentColor,
                        ),
                      ),
                    )
                  : imagePath != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        imagePath!,
                        width: 50,
                        height: 50,
                        cacheWidth: 192,
                        cacheHeight: 192,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.person_rounded,
                            color: accentColor,
                            size: 26,
                          );
                        },
                      ),
                    )
                  : Icon(Icons.person_rounded, color: accentColor, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LiveTranslatedText(
                    title,
                    style: GoogleFonts.poppins(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  LiveTranslatedText(
                    subtitle,
                    style: GoogleFonts.poppins(
                      color: tokens.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: tokens.textMuted,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

