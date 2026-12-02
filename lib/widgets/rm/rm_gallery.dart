import 'package:flutter/material.dart';

import '../../core/config/dev_tools.dart';
import 'rm_components.dart';
import 'rm_overlays.dart';

class RmGalleryPage extends StatelessWidget {
  const RmGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!DevTools.isAvailable) {
      return const SizedBox.shrink();
    }

    return RmScaffold(
      appBar: const RmAppBar(title: 'Design system'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          RmButton(label: 'Primary', onPressed: _noop),
          SizedBox(height: 12),
          RmButton(label: 'Loading', onPressed: _noop, loading: true),
          SizedBox(height: 12),
          RmAmount(123456),
          SizedBox(height: 12),
          RmStatusBadge(label: 'Paid', type: RmStatusType.paid),
          SizedBox(height: 12),
          RmOfflineBanner(),
          SizedBox(height: 12),
          RmStepper(steps: ['Shop', 'Products', 'Payment'], currentStep: 1),
        ],
      ),
    );
  }
}

void _noop() {}
