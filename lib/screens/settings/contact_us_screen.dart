import 'package:flutter/material.dart';

import 'widgets/contact_section.dart';
import 'widgets/standalone_support_screen.dart';

/// Standalone Contact Us page opened from the employee Profile screen.
class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const StandaloneSupportScreen(
      title: 'Help & Support',
      child: ContactSection(),
    );
  }
}
