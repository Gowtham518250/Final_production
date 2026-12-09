import '../../live_translated_text.dart';
import '../../widgets/offline_first_text.dart';
import '../../tour/tour.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import '../../language_provider.dart';
import '../../localization.dart';
import '../../speech_locale_policy.dart';
import '../../voice_billing_localization.dart';
import '../../app_motion.dart';
import 'controllers/sales_entry_provider.dart';
import 'widgets/premium_product_entry.dart';
import 'widgets/smart_payment_section.dart';
import 'widgets/bill_preview_dialog.dart';

class SalesEntryScreen extends StatelessWidget {
  const SalesEntryScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SalesEntryProvider(),
      child: const _SalesEntryView(),
    );
  }
}

class _SalesEntryView extends StatefulWidget {
  const _SalesEntryView({Key? key}) : super(key: key);

  @override
  State<_SalesEntryView> createState() => _SalesEntryViewState();
}

class _SalesEntryViewState extends State<_SalesEntryView> {
  final Record _audioRecorder = Record();
  bool _isListening = false;
  final ValueNotifier<int> _recordSecondsNotifier = ValueNotifier<int>(0);
  Timer? _recordTimer;
  bool _finalizingVoice = false;

  Future<void> _startListening(BuildContext context) async {
    if (_finalizingVoice ||
        context.read<SalesEntryProvider>().isVoiceProcessing)
      return;

    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!mounted) return;
      if (!hasPermission) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LiveTranslatedText(
              'To speak your bill instead of typing, allow microphone access. Tap to try again.',
            ),
          ),
        );
        return;
      }

      final directory = await getTemporaryDirectory();
      final audioPath =
          '${directory.path}${Platform.pathSeparator}retail_mind_billing_${DateTime.now().microsecondsSinceEpoch}.wav';
      await _audioRecorder.start(
        path: audioPath,
        encoder: AudioEncoder.wav,
        samplingRate: 16000,
      );
      if (!mounted) {
        await _audioRecorder.stop();
        return;
      }

      setState(() {
        _isListening = true;
        _recordSecondsNotifier.value = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_isListening) {
          timer.cancel();
          return;
        }
        if (_recordSecondsNotifier.value >= 59) {
          unawaited(_stopListening(context));
          return;
        }
        _recordSecondsNotifier.value++;
      });
    } catch (error) {
      _recordTimer?.cancel();
      if (!mounted) return;
      setState(() => _isListening = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LiveTranslatedText(
            'Could not start recording. Check microphone permission and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _stopListening(BuildContext context) async {
    if (!_isListening || _finalizingVoice) return;
    _finalizingVoice = true;
    _recordTimer?.cancel();
    _recordTimer = null;
    String? audioPath;

    try {
      audioPath = await _audioRecorder.stop();
      if (!mounted) return;
      setState(() => _isListening = false);

      if (audioPath == null ||
          audioPath.trim().isEmpty ||
          !await File(audioPath).exists()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LiveTranslatedText(
              'No audio was recorded. Please try again.',
            ),
          ),
        );
        return;
      }

      final provider = context.read<SalesEntryProvider>();
      final selectedLanguage = context
          .read<LanguageProvider>()
          .locale
          .languageCode;
      final speechLocale = SpeechLocalePolicy.toSpeechLocaleCode(
        selectedLanguage,
      );
      await provider.processVoiceRecording(
        audioPath,
        languageCode: speechLocale,
      );
      if (!mounted) return;

      final message = provider.lastVoiceMessage;
      if (message != null && message.trim().isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: LiveTranslatedText(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LiveTranslatedText(
            'Voice billing failed. Please retry or enter items manually.',
          ),
        ),
      );
    } finally {
      if (audioPath != null) {
        try {
          final recordingFile = File(audioPath);
          if (await recordingFile.exists()) await recordingFile.delete();
        } catch (_) {
          // Temporary audio cleanup must not hide the billing result.
        }
      }
      _finalizingVoice = false;
    }
  }

  Widget _buildVoiceRecognitionSummary(
    SalesEntryProvider provider,
    Locale selectedLocale,
  ) {
    final transcript = provider.lastVoiceTranscript?.trim() ?? '';
    final interpretation = provider.lastVoiceInterpretation?.trim() ?? '';
    final items = provider.lastVoiceDetectedItems;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC7D2FE)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.graphic_eq_rounded,
                color: Color(0xFF4F46E5),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  VoiceBillingLocalization.label(
                    'Voice recognition result',
                    selectedLocale.languageCode,
                  ),
                  locale: selectedLocale,
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1E293B),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (transcript.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              VoiceBillingLocalization.label(
                'What I heard',
                selectedLocale.languageCode,
              ),
              locale: selectedLocale,
              style: GoogleFonts.poppins(
                color: const Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              AppLocalization.translateText(
                transcript,
                languageCode: selectedLocale.languageCode,
              ),
              style: GoogleFonts.poppins(
                color: const Color(0xFF111827),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
          if (interpretation.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              VoiceBillingLocalization.label(
                'AI understood',
                selectedLocale.languageCode,
              ),
              locale: selectedLocale,
              style: GoogleFonts.poppins(
                color: const Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalization.translateText(
                interpretation,
                languageCode: selectedLocale.languageCode,
              ),
              locale: selectedLocale,
              style: GoogleFonts.poppins(
                color: const Color(0xFF3730A3),
                fontSize: 12,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              VoiceBillingLocalization.label(
                'Detected items',
                selectedLocale.languageCode,
              ),
              locale: selectedLocale,
              style: GoogleFonts.poppins(
                color: const Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            ...items
                .take(8)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Color(0xFF10B981),
                          size: 16,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          // DISPLAY ONLY: itemName stays the English/catalogue name.
                          child: OfflineFirstText(
                            item.itemName,
                            kind: DisplayKind.productName,
                            locale: selectedLocale,
                            style: GoogleFonts.poppins(
                              color: const Color(0xFF1E293B),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)} × ₹${item.price.toStringAsFixed(2)}',
                          style: GoogleFonts.robotoMono(
                            color: const Color(0xFF334155),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 9),
          Text(
            VoiceBillingLocalization.label(
              'Review every product, quantity, and price before saving the sale.',
              selectedLocale.languageCode,
            ),
            locale: selectedLocale,
            style: GoogleFonts.poppins(
              color: const Color(0xFF92400E),
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  String _voiceExampleFor(String languageCode) {
    const examples = <String, String>{
      'en':
          'Example: “2 kg rice 50, 1 oil 150.” Say the item, quantity, and unit price.',
      'te':
          'ఉదాహరణ: “2 కిలోల బియ్యం 50, 1 నూనె 150.” వస్తువు, పరిమాణం, ఒక్కొక్కటి ధర చెప్పండి.',
      'hi':
          'उदाहरण: “2 किलो चावल 50, 1 तेल 150।” वस्तु, मात्रा और प्रति इकाई कीमत बोलें।',
      'ta':
          'எடுத்துக்காட்டு: “2 கிலோ அரிசி 50, 1 எண்ணெய் 150.” பொருள், அளவு, ஒரு பொருளின் விலையைச் சொல்லுங்கள்.',
      'kn':
          'ಉದಾಹರಣೆ: “2 ಕೆಜಿ ಅಕ್ಕಿ 50, 1 ಎಣ್ಣೆ 150.” ವಸ್ತು, ಪ್ರಮಾಣ ಮತ್ತು ಪ್ರತಿ ಘಟಕದ ಬೆಲೆಯನ್ನು ಹೇಳಿ.',
      'ml':
          'ഉദാഹരണം: “2 കിലോ അരി 50, 1 എണ്ണ 150.” ഇനം, അളവ്, ഒരു യൂണിറ്റിന്റെ വില പറയുക.',
      'mr':
          'उदाहरण: “2 किलो तांदूळ 50, 1 तेल 150.” वस्तू, प्रमाण आणि प्रति युनिट किंमत सांगा.',
      'bn':
          'উদাহরণ: “2 কেজি চাল 50, 1 তেল 150।” পণ্য, পরিমাণ ও প্রতি ইউনিটের দাম বলুন।',
      'gu':
          'ઉદાહરણ: “2 કિલો ચોખા 50, 1 તેલ 150.” વસ્તુ, જથ્થો અને પ્રતિ એકમ કિંમત બોલો.',
      'pa':
          'ਉਦਾਹਰਨ: “2 ਕਿਲੋ ਚੌਲ 50, 1 ਤੇਲ 150।” ਚੀਜ਼, ਮਾਤਰਾ ਅਤੇ ਪ੍ਰਤੀ ਇਕਾਈ ਕੀਮਤ ਦੱਸੋ।',
    };
    return examples[languageCode.toLowerCase()] ?? examples['te']!;
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recordSecondsNotifier.dispose();
    unawaited(_audioRecorder.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SalesEntryProvider>();
    final selectedLocale = context.watch<LanguageProvider>().locale;
    final colors = Theme.of(context).colorScheme;

    return FeatureTour(
      featureId: 'sales_entry',
      steps: BillingTourSteps.steps,
      onTourComplete: () {
        // Optional: Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Great! You\'ve learned how to create bills.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          centerTitle: false,
          title: LiveTranslatedText(
            'New Sale',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: 224,
              ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Large Search Bar with Barcode Support
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search,
                        color: colors.onSurfaceVariant,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hint: LiveTranslatedText(
                              'Search products or scan barcode...',
                            ),
                            border: InputBorder.none,
                          ),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.qr_code_scanner,
                          color: colors.onPrimaryContainer,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Voice Command Section
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LiveTranslatedText(
                              'Voice billing',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Selector<SalesEntryProvider, bool>(
                              selector: (_, state) => state.isVoiceProcessing,
                              builder: (context, isProcessing, _) =>
                                  ValueListenableBuilder<int>(
                                    valueListenable: _recordSecondsNotifier,
                                    builder: (context, seconds, __) => LiveTranslatedText(
                                      isProcessing
                                          ? 'Groq is transcribing and matching your inventory…'
                                          : _isListening
                                          ? 'Recording… $seconds s. Tap the mic to finish.'
                                          : 'Speak product names, quantities and optional prices.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Selector<SalesEntryProvider, bool>(
                        selector: (_, state) => state.isVoiceProcessing,
                        builder: (context, isProcessing, _) =>
                            AnimatedMicButton(
                              listening: _isListening,
                              processing: isProcessing || _finalizingVoice,
                              size: 56,
                              onTap: isProcessing || _finalizingVoice
                                  ? null
                                  : _isListening
                                  ? () => _stopListening(context)
                                  : () => _startListening(context),
                            ),
                      ),
                    ],
                  ),
                ),
                Consumer<SalesEntryProvider>(
                  builder: (context, summaryProvider, _) {
                    final hasSummary =
                        summaryProvider.lastVoiceTranscript
                                ?.trim()
                                .isNotEmpty ==
                            true ||
                        summaryProvider.lastVoiceInterpretation
                                ?.trim()
                                .isNotEmpty ==
                            true ||
                        summaryProvider.lastVoiceDetectedItems.isNotEmpty;
                    return hasSummary
                        ? _buildVoiceRecognitionSummary(
                            summaryProvider,
                            selectedLocale,
                          )
                        : const SizedBox.shrink();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
                  child: Text(
                    _voiceExampleFor(selectedLocale.languageCode),
                    locale: selectedLocale,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      height: 1.35,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Customer Section
                LiveTranslatedText(
                  'Customer details',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _CustomerField(
                        controller: provider.customerPhoneController,
                        hint: VoiceBillingLocalization.label(
                          'Phone Number',
                          selectedLocale.languageCode,
                        ),
                        icon: Icons.phone,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: _CustomerField(
                        controller: provider.customerNameController,
                        hint: VoiceBillingLocalization.label(
                          'Customer Name',
                          selectedLocale.languageCode,
                        ),
                        icon: Icons.person,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Product Entry List
                const PremiumProductEntryList(),

                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: provider.addEntry,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const LiveTranslatedText('Add item'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
                const SmartPaymentSection(),
              ],
            ),
          ),

          // Sticky Bottom Action Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Consumer<SalesEntryProvider>(
              builder: (context, actionProvider, _) => SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(color: colors.outlineVariant),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Grand Total Display
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LiveTranslatedText(
                                  'Grand Total',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                                Selector<SalesEntryProvider, double>(
                                  selector: (_, state) => state.totalAmount,
                                  builder: (context, total, _) =>
                                      AnimatedAmountText(
                                        value: total,
                                        style: GoogleFonts.spaceMono(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildActionButton(
                              icon: Icons.receipt_long_rounded,
                              label: 'Generate Bill',
                              isPrimary: false,
                              isLoading: false,
                              onPressed: () async {
                                HapticFeedback.lightImpact();
                                // Preview and saved invoice must use the same stable bill number.
                                final invoiceNumber = await provider
                                    .ensureDraftBillNumber();
                                if (!mounted) return;
                                showDialog(
                                  context: context,
                                  builder: (_) => ChangeNotifierProvider.value(
                                    value: provider,
                                    child: BillPreviewDialog(
                                      invoiceNumber: invoiceNumber,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildActionButton(
                              icon: Icons.check_circle_rounded,
                              label: 'Save Sale',
                              isPrimary: true,
                              isLoading: actionProvider.isSaving,
                              onPressed: () async {
                                if (provider.isSaving) return;
                                HapticFeedback.mediumImpact();
                                // Save Sale: Persists invoice + updates dashboard instantly
                                // Show loading indicator
                                if (mounted) {
                                  showDialog(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (ctx) => const Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                  );
                                }

                                final success = await provider.submitSale(
                                  refreshDashboard: false,
                                );

                                if (!mounted) return;
                                Navigator.of(context).pop();

                                if (success) {
                                  HapticFeedback.heavyImpact();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: const Row(
                                        children: [
                                          Icon(
                                            Icons.check_circle,
                                            color: Colors.white,
                                          ),
                                          SizedBox(width: 8),
                                          LiveTranslatedText(
                                            'Sale saved successfully',
                                          ),
                                        ],
                                      ),
                                      backgroundColor: const Color(0xFF10B981),
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  Navigator.pop(context);
                                } else {
                                  HapticFeedback.vibrate();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: const Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            color: Colors.white,
                                          ),
                                          SizedBox(width: 8),
                                          LiveTranslatedText(
                                            'Failed to save sale. Please try again.',
                                          ),
                                        ],
                                      ),
                                      backgroundColor: const Color(0xFFEF4444),
                                      duration: const Duration(seconds: 3),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        child: _buildActionButton(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Save as credit',
                          isPrimary: false,
                          isLoading: actionProvider.isSaving,
                          onPressed: () async {
                            HapticFeedback.mediumImpact();
                            if (mounted) {
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (ctx) => const Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFFF59E0B),
                                  ),
                                ),
                              );
                            }

                            final success = await provider.saveAsCredit(
                              refreshDashboard: false,
                            );

                            if (!mounted) return;
                            Navigator.of(context).pop();

                            if (success) {
                              HapticFeedback.heavyImpact();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: LiveTranslatedText(
                                    'Credit sale saved successfully',
                                  ),
                                  backgroundColor: Color(0xFFF59E0B),
                                  duration: Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              Navigator.pop(context);
                            } else {
                              HapticFeedback.vibrate();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: LiveTranslatedText(
                                    'Failed to save credit sale. Please try again.',
                                  ),
                                  backgroundColor: Color(0xFFEF4444),
                                  duration: Duration(seconds: 3),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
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

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required bool isPrimary,
    required VoidCallback onPressed,
    bool isLoading = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final buttonStyle = isPrimary
        ? FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: colors.onSurface,
            side: BorderSide(color: colors.outline),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          );
    final buttonIcon = isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: isPrimary ? colors.onPrimary : colors.primary,
            ),
          )
        : Icon(icon, size: 18);
    final buttonLabel = LiveTranslatedText(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return SizedBox(
      height: 48,
      child: isPrimary
          ? FilledButton.icon(
              onPressed: isLoading ? null : onPressed,
              style: buttonStyle,
              icon: buttonIcon,
              label: buttonLabel,
            )
          : OutlinedButton.icon(
              onPressed: isLoading ? null : onPressed,
              style: buttonStyle,
              icon: buttonIcon,
              label: buttonLabel,
            ),
    );
  }
}

class _CustomerField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;

  const _CustomerField({
    required this.controller,
    required this.hint,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: TextField(
        controller: controller,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          prefixIcon: Icon(icon, size: 18, color: colors.onSurfaceVariant),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
      ),
    );
  }
}
