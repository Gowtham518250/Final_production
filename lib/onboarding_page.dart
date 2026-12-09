import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'live_translated_text.dart';
import 'visual_widgets.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Data model
// ─────────────────────────────────────────────────────────────────────────────
class _Slide {
  final String titleTelugu;
  final String titleEnglish;
  final String subtitleTelugu;
  final String subtitleEnglish;
  final String descTelugu;
  final String descEnglish;

  const _Slide({
    required this.titleTelugu,
    required this.titleEnglish,
    required this.subtitleTelugu,
    required this.subtitleEnglish,
    required this.descTelugu,
    required this.descEnglish,
  });
}

const _slides = [
  _Slide(
    titleTelugu: 'మీ దుకాణానికి స్వాగతం',
    titleEnglish: 'Welcome to Retail Mind',
    subtitleTelugu: 'మీ దుకాణాన్ని సులభంగా నిర్వహించండి',
    subtitleEnglish: 'Manage your shop easily',
    descTelugu:
        'భారతీయ చిన్న వ్యాపారుల కోసం ప్రత్యేకంగా తయారైన యాప్. అన్నీ ఒకే చోట.',
    descEnglish:
        'Built specially for Indian shop owners. Everything in one place.',
  ),
  _Slide(
    titleTelugu: 'UPI పేమెంట్లు వెంటనే చూడండి',
    titleEnglish: 'See When Customers Pay You',
    subtitleTelugu: 'Paytm, PhonePe, GPay — అన్నీ గుర్తించి చూపిస్తాయి',
    subtitleEnglish: 'Paytm, PhonePe, GPay — Detected Automatically',
    descTelugu:
        'కస్టమర్ పేమెంట్ చేసిన వెంటనే మీ ఫోన్ చెప్తుంది "రూపాయలు వచ్చాయి". ప్రత్యేకంగా పరికరం అవసరం లేదు!',
    descEnglish:
        'Your phone announces every payment instantly. No special device needed.',
  ),
  _Slide(
    titleTelugu: 'బిల్లు చేయడం చాలా సులభం',
    titleEnglish: 'Make Bills Quickly',
    subtitleTelugu: '10 సెకన్లలో బిల్లు తయారు',
    subtitleEnglish: 'Create a Bill in Under 10 Seconds',
    descTelugu:
        'బార్కోడ్ స్కాన్ చేయండి లేదా పేరు టైప్ చేయండి. బిల్లు రెడీ. WhatsApp కి పంపించండి.',
    descEnglish:
        'Scan barcode or type item name. Bill is ready. Share on WhatsApp instantly.',
  ),
  _Slide(
    titleTelugu: 'అప్పుల లెక్క సులభం',
    titleEnglish: 'Track Customer Credit',
    subtitleTelugu: 'ఎవరు ఎంత అప్పు చేశారో తెలుసుకోండి',
    subtitleEnglish: 'Remember Who Owes You',
    descTelugu:
        'కస్టమర్ల అప్పు రికార్డ్ చేయండి. వారికి WhatsApp రిమైండర్ పంపించండి. డబ్బు సేకరించండి.',
    descEnglish:
        'Record customer dues. Send WhatsApp reminders. Collect your money.',
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// Onboarding widget
// ─────────────────────────────────────────────────────────────────────────────
class OnboardingPage extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingPage({Key? key, required this.onComplete}) : super(key: key);

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  Future<void> _completeOnboarding() async {
    widget.onComplete();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goNext() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryNavy,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: TextButton(
                  onPressed: _completeOnboarding,
                  child: LiveTranslatedText(
                    'Skip',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ),

            // Page content
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                itemCount: _slides.length,
                itemBuilder: (_, i) => _SlideContent(
                  slide: _slides[i],
                  isCurrent: i == _currentPage,
                ),
              ),
            ),

            // Bottom controls
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dot indicators
                  _DotRow(
                    count: _slides.length,
                    current: _currentPage,
                  ),

                  const SizedBox(height: 24),

                  // Back + Next row
                  Row(
                    children: [
                      if (_currentPage > 0)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: LiveTranslatedText(
                              'Back',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (_currentPage > 0) const SizedBox(width: 12),
                      Expanded(
                        flex: _currentPage > 0 ? 1 : 2,
                        child: ElevatedButton(
                          onPressed: _goNext,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.upiBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: LiveTranslatedText(
                            _currentPage == _slides.length - 1
                                ? 'Get Started'
                                : 'Next',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Slide content
// ─────────────────────────────────────────────────────────────────────────────
class _SlideContent extends StatelessWidget {
  final _Slide slide;
  final bool isCurrent;

  const _SlideContent({
    required this.slide,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final isTelugu = Localizations.localeOf(context).languageCode == 'te';
    final displayTitle = isTelugu ? slide.titleTelugu : slide.titleEnglish;
    final displaySubtitle = isTelugu
        ? slide.subtitleTelugu
        : slide.subtitleEnglish;
    final displayDescription = isTelugu ? slide.descTelugu : slide.descEnglish;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Brand header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.upiBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.upiBlue.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              'RETAIL MIND',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.upiBlue,
                letterSpacing: 1.5,
              ),
            ),
          ),

          const SizedBox(height: 48),

          // Title
          LiveTranslatedText(
            displayTitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.2,
            ),
          ),

          const SizedBox(height: 12),

          // Subtitle
          LiveTranslatedText(
            displaySubtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.upiBlue,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 24),

          // Description
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            child: LiveTranslatedText(
              displayDescription,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.85),
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dot indicators
// ─────────────────────────────────────────────────────────────────────────────
class _DotRow extends StatelessWidget {
  final int count;
  final int current;

  const _DotRow({
    required this.count,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          width: active ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            color: active ? AppColors.upiBlue : Colors.white.withValues(alpha: 0.3),
          ),
        );
      }),
    );
  }
}
