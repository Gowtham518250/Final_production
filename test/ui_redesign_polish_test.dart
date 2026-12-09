import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:retail_mind/chatbot_page.dart';
import 'package:retail_mind/language_provider.dart';
import 'package:retail_mind/widgets/dashboard/dashboard_action_dock.dart';
import 'package:retail_mind/widgets/dashboard/profile_header.dart';
import 'package:retail_mind/widgets/dashboard/welcome_card.dart';

void main() {
  testWidgets(
    'NavyProfileHeader wraps long top product pill cleanly on 320px width',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NavyProfileHeader(
                shopName: 'Sri Lakshmi Super Market & Kirana Store',
                todayRevenue: 14500,
                dailyGrowth: 12.5,
                totalTransactions: 28,
                averageSale: 518,
                todayTopProduct: 'Premium Sona Masoori Steam Rice 25kg Bag',
                onSettingsTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('28 Bills'), findsOneWidget);
    },
  );

  testWidgets('WelcomeCard uses Retail Mind branding and dismisses cleanly', (
    tester,
  ) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WelcomeCard(
            onDismiss: () => dismissed = true,
            onNewBill: () {},
            onTodayMoney: () {},
            onCheckStock: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Retail Mind! 👋'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(dismissed, isTrue);
  });

  testWidgets('DashboardActionDock adapts non-primary cards to dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          bottomNavigationBar: DashboardActionDock(
            backgroundColor: const Color(0xFF121A2B),
            borderColor: const Color(0xFF23304A),
            items: [
              DashboardActionItem(
                icon: Icons.add_shopping_cart_rounded,
                label: 'New Bill',
                color: const Color(0xFF059669),
                primary: true,
                onTap: () {},
              ),
              DashboardActionItem(
                icon: Icons.support_agent_rounded,
                label: 'Help & Support',
                color: const Color(0xFF4F46E5),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Help & Support'), findsOneWidget);
  });

  testWidgets('ChatbotPage renders dark mode, compact promo & quick actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<LanguageProvider>(
        create: (_) => LanguageProvider(),
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const ChatbotPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.text('See Retail Mind in action'), findsOneWidget);
    expect(find.text('Create bill: 2 kg rice at ₹50'), findsOneWidget);
  });
}
