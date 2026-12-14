import 'package:flutter/material.dart';

import 'live_translated_text.dart';
import 'scoped_shared_preferences.dart';

/// Blocks owner-only destinations while the owner account is in Worker Mode.
///
/// This is a client navigation boundary. Backend endpoints must continue to
/// enforce ownership and staff permissions independently.
class OwnerModeAccessGate extends StatefulWidget {
  final Widget child;

  const OwnerModeAccessGate({super.key, required this.child});

  @override
  State<OwnerModeAccessGate> createState() => _OwnerModeAccessGateState();
}

class _OwnerModeAccessGateState extends State<OwnerModeAccessGate> {
  late Future<bool> _staffModeFuture;

  @override
  void initState() {
    super.initState();
    _staffModeFuture = _loadStaffMode();
  }

  Future<bool> _loadStaffMode() async {
    return await ScopedSharedPreferences.getBool('is_staff_mode') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _staffModeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: const Text('Checking access')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        // Fail closed if local role state cannot be read. Owners can return
        // to Dashboard and retry after their session state has loaded.
        if (snapshot.hasError || snapshot.data == true) {
          return const OwnerModeRestrictedPage();
        }

        return widget.child;
      },
    );
  }
}

class OwnerModeRestrictedPage extends StatelessWidget {
  const OwnerModeRestrictedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const LiveTranslatedText('Owner access required')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 54,
                  color: colors.primary,
                ),
                const SizedBox(height: 18),
                const LiveTranslatedText(
                  'This section is available only in Owner Mode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                LiveTranslatedText(
                  'AI tools, subscription plans and owner management settings '
                  'are not available to worker accounts. Switch to Owner Mode '
                  'from the Dashboard and complete owner verification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                    '/dashboard',
                    (route) => false,
                  ),
                  icon: const Icon(Icons.dashboard_outlined),
                  label: const LiveTranslatedText('Go to Dashboard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
