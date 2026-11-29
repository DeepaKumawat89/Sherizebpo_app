import 'package:flutter/material.dart';

import 'widgets/faq_section.dart';
import 'widgets/standalone_support_screen.dart';

/// Standalone FAQs page opened from the employee Profile screen.
class FaqsScreen extends StatelessWidget {
  const FaqsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const StandaloneSupportScreen(
      title: 'FAQs',
      child: FaqSection(),
    );
  }
}
