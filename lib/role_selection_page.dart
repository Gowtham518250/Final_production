import 'live_translated_text.dart';
import 'app_localizations.dart';
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'otp_service.dart';
import 'visual_widgets.dart';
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
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _mainController,
      curve: Curves.easeIn,
    );
    _slideAnimation = Tween<double>(begin: 30, end: 0).animate(
      CurvedAnimation(parent: _mainController, curve: Curves.easeOutQuart),
    );
    _mainController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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

    final controller = TextEditingController();
    try {
      final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.darkCard,
          title: LiveTranslatedText(
            'Staff Login',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiveTranslatedText(
                'Enter your 4-digit Staff PIN',
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: Colors.white,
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
                    color: Colors.white70,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.darkBorder),
                  ),
                  filled: true,
                  fillColor: AppColors.darkSurface,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const LiveTranslatedText(
                'CANCEL',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigoAccent,
              ),
              child: const LiveTranslatedText('LOGIN'),
            ),
          ],
        ),
      );

      if (!mounted || result == null || result.length != 4) return;

      Map<String, dynamic>? matchedWorker;
      for (final item in workers) {
        if (item is! Map) continue;
        final pin = item['pin']?.toString().trim() ?? '';
        if (pin.isNotEmpty && pin == result) {
          matchedWorker = Map<String, dynamic>.from(item);
          break;
        }
      }

      if (matchedWorker == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: LiveTranslatedText('❌ Invalid Staff PIN'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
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
  }

  Future<void> _startOwnerVerification() async {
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
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: LiveTranslatedText(
          'Owner Authentication',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: LiveTranslatedText(
          'How would you like to verify your identity?',
          style: GoogleFonts.poppins(color: Colors.white60, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _proceedWithOTPVerification();
            },
            child: LiveTranslatedText(
              'Email OTP',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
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
              backgroundColor: const Color(0xFF8B5CF6),
            ),
          ),
        ],
      ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.mark_email_read_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LiveTranslatedText(
                  'Verification PIN dispatched! Please check $_ownerEmail',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF6366F1),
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
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          // Background decorations (borrowed from login)
          Positioned(
            top: -100,
            right: -50,
            child: _Circle(
              size: 300,
              color: Colors.indigo.withValues(alpha: 0.15),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: _Circle(
              size: 250,
              color: Colors.purple.withValues(alpha: 0.15),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: AnimatedBuilder(
                    animation: _slideAnimation,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, _slideAnimation.value),
                      child: child,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // App Logo
                          Hero(
                            tag: 'app_logo',
                            child: Image.asset(
                              'assets/shop_logo.png',
                              width: 80,
                              height: 80,
                              cacheWidth: 256,
                              cacheHeight: 256,
                              errorBuilder: (c, e, s) => const Icon(
                                Icons.shield_rounded,
                                size: 80,
                                color: Colors.indigo,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          LiveTranslatedText(
                            'Identity Verification',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          LiveTranslatedText(
                            'Are you the Owner or a Staff Member?',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () async {
                              final voice = GuidedVoiceService.instance;
                              if (voice.isSpeaking) {
                                await voice.stop();
                              } else {
                                await voice.speakStep(
                                  _isVerifying ? 'ownerOtp' : 'roleSelection',
                                  context
                                      .read<LanguageProvider>()
                                      .locale
                                      .languageCode,
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                            ),
                            label: const LiveTranslatedText(
                              'Listen to this page',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(height: 48),

                          if (!_isVerifying)
                            _buildRoleSelection()
                          else
                            _buildOTPInput(),

                          if (_error != null) ...[
                            const SizedBox(height: 16),
                            LiveTranslatedText(
                              _error!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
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
                              child: const LiveTranslatedText('Login Again'),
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
          // Keep a visible back-to-login control above the scrollable content.
          Positioned(
            top: 8,
            left: 8,
            child: SafeArea(
              child: Material(
                color: Colors.white.withValues(alpha: 0.10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: IconButton(
                  tooltip: 'Back to Login',
                  onPressed: _returnToLogin,
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleSelection() {
    final localizations = AppLocalizations.of(context);
    return Column(
      children: [
        _RoleCard(
          title: localizations.translate('ownerRoleCardTitle'),
          subtitle: localizations.translate('ownerRoleCardSubtitle'),
          imagePath: 'assets/owner.png',
          color: Colors.indigoAccent,
          onTap: _sendingOTP || _ownerEmailLoading
              ? null
              : _startOwnerVerification,
          isLoading: _sendingOTP || _ownerEmailLoading,
        ),
        const SizedBox(height: 20),
        _RoleCard(
          title: localizations.translate('staffRoleCardTitle'),
          subtitle: localizations.translate('staffRoleCardSubtitle'),
          imagePath: 'assets/worker.png',
          color: Colors.teal,
          onTap: _sendingOTP ? null : _selectStaff,
          isLoading: false,
        ),
      ],
    );
  }

  Widget _buildOTPInput() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.mail_outline_rounded,
            color: Colors.indigoAccent,
            size: 48,
          ),
          const SizedBox(height: 16),
          LiveTranslatedText(
            'Check your Email',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          LiveTranslatedText(
            'We sent a 6-digit PIN to $_ownerEmail',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: GuidedDictationExclusion(
                  child: OtpCodeInput(
                    controller: _otpController,
                    focusNode: _otpFocusNode,
                    textColor: Colors.white,
                    fillColor: AppColors.darkSurface,
                    borderColor: AppColors.darkBorder,
                    focusedBorderColor: Colors.indigoAccent,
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
                color: Colors.white70,
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _sendingOTP ? null : _verifyOTP,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigoAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _sendingOTP
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const LiveTranslatedText('Verify PIN'),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _isVerifying = false),
            child: const LiveTranslatedText(
              'Go Back',
              style: TextStyle(color: Colors.white54),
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
  final Color color;
  final VoidCallback? onTap;
  final bool isLoading;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    this.imagePath,
    required this.color,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.darkBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: isLoading
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  : imagePath != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        imagePath!,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.person_rounded,
                            color: color,
                            size: 24,
                          );
                        },
                      ),
                    )
                  : Icon(Icons.person_rounded, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LiveTranslatedText(
                    title,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  LiveTranslatedText(
                    subtitle,
                    style: GoogleFonts.poppins(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white24,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  final double size;
  final Color color;
  const _Circle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
