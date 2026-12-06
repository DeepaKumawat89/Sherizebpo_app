

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
 
import '../../../../core/constants/constants.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../widgets/custom_button.dart';
import '../../../../widgets/custom_text_field.dart';
import '../../../../widgets/custom_popup_menu.dart';
import '../../../../services/support_service.dart';
import '../../../../core/utils/snackbar_utils.dart';
 
class ContactSection extends StatefulWidget {
  const ContactSection({Key? key}) : super(key: key);
 
  @override
  State<ContactSection> createState() => _ContactSectionState();
}
 
class _ContactSectionState extends State<ContactSection> {
  static const int _maxScreenshotBytes = 8 * 1024 * 1024;
  final ImagePicker _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
 
  String _issueType = 'General Inquiry';
  XFile? _screenshot;
  bool _isSubmittingForm = false;
 
  final List<String> _issueTypes = [
    'General Inquiry',
    'Task Issue',
    'Payment Problem',
    'Account Settings',
    'Report a Bug',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _recoverLostScreenshot();
  }
 
  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }
 
  Future<void> _pickScreenshot() async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (pickedFile != null) {
        await _acceptScreenshot(pickedFile);
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError('Failed to pick image: $e');
      }
    }
  }

  Future<void> _recoverLostScreenshot() async {
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return;
      if (response.exception != null) throw response.exception!;
      final files = response.files;
      if (files != null && files.isNotEmpty) {
        await _acceptScreenshot(files.first);
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError('Could not recover the selected screenshot: $e');
      }
    }
  }

  Future<void> _acceptScreenshot(XFile screenshot) async {
    final length = await screenshot.length();
    if (length <= 0 || length > _maxScreenshotBytes) {
      if (mounted) {
        SnackBarUtils.showError('Choose a screenshot smaller than 8 MB.');
      }
      return;
    }
    if (mounted) setState(() => _screenshot = screenshot);
  }
 
  void _submitSupportRequest() async {
    if (!_formKey.currentState!.validate()) return;
 
    setState(() => _isSubmittingForm = true);
 
    final error = await SupportService().submitSupportRequest(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      subject: _subjectController.text.trim(),
      message: _messageController.text.trim(),
      issueType: _issueType,
      screenshot: _screenshot,
    );
 
    if (!mounted) return;
 
    setState(() => _isSubmittingForm = false);
 
    if (error == null) {
      // Success
      SnackBarUtils.showSuccess('Support request submitted successfully.');
 
      // Clear Form
      _formKey.currentState!.reset();
      _nameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _subjectController.clear();
      _messageController.clear();
      setState(() {
        _issueType = 'General Inquiry';
        _screenshot = null;
      });
    } else {
      // Error
      SnackBarUtils.showError(error);
    }
  }
 
  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        SnackBarUtils.showError('Could not open $urlString');
      }
    }
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasScreenshot = _screenshot != null;
    final dividerColor = Theme.of(context).dividerColor.withValues(alpha: 0.1);
 
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.screenPaddingH,
        vertical: AppSizes.md,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SupportIntroCard(isDark: isDark),
              const SizedBox(height: AppSizes.xl),
              // Quick Reach Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick Contact',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: isDark ? Colors.white : AppColors.textDark,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primary
                          .withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius:
                          BorderRadius.circular(AppSizes.radiusRound),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.clock,
                          size: 12,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          AppConstants.supportHours,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.md),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _QuickContactCard(
                        icon: LucideIcons.mail,
                        title: 'Email Us',
                        subtitle: AppConstants.supportEmail,
                        color: AppColors.primary,
                        onTap: () =>
                            _launchUrl('mailto:${AppConstants.supportEmail}'),
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: AppSizes.md),
                    Expanded(
                      child: _QuickContactCard(
                        icon: LucideIcons.phone,
                        title: 'Call Us',
                        subtitle: AppConstants.supportPhone,
                        color: AppColors.info,
                        onTap: () =>
                            _launchUrl('tel:${AppConstants.supportPhone}'),
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.xl),
 
              // Divider
              Row(
                children: [
                  Expanded(child: Divider(color: dividerColor)),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSizes.md),
                    child: Text(
                      'Or Submit a Request',
                      style: TextStyle(
                        color: isDark ? Colors.white54 : AppColors.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: dividerColor)),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
 
              // Contact Form
              Container(
                padding: const EdgeInsets.all(AppSizes.lg),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(AppSizes.radiusXl),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppColors.textDark.withValues(alpha: 0.06),
                  ),
                  boxShadow: isDark ? null : AppDecorations.shadowMd,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius:
                                  BorderRadius.circular(AppSizes.radiusMd),
                            ),
                            child: const Icon(
                              LucideIcons.messageSquare,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: AppSizes.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tell us what happened',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Share the details and our team will get back to you.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: isDark
                                        ? Colors.white54
                                        : AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSizes.lg),
 
                      // Issue Type Dropdown
                      Text(
                        'Issue Type',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : AppColors.textBody,
                        ),
                      ),
                      const SizedBox(height: AppSizes.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.base),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Theme.of(context).scaffoldBackgroundColor
                              : AppColors.surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusLg),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : AppColors.textDark.withValues(alpha: 0.08),
                          ),
                        ),
                        child: CustomPopupMenuFormField<String>(
                          initialValue: _issueType,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.textDark,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() => _issueType = newValue);
                            }
                          },
                          items: _issueTypes
                              .map((value) => CustomPopupMenuItem<String>(
                                    value: value,
                                    label: value,
                                  ))
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: AppSizes.base),
 
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _nameController,
                              label: 'Full Name',
                              hintText: 'John Doe',
                              prefixIcon: LucideIcons.user,
                              validator: (value) =>
                                  value == null || value.isEmpty
                                      ? 'Required'
                                      : null,
                            ),
                          ),
                          const SizedBox(width: AppSizes.md),
                          Expanded(
                            child: CustomTextField(
                              controller: _phoneController,
                              label: 'Phone (Optional)',
                              hintText: '+1 234...',
                              prefixIcon: LucideIcons.phone,
                              keyboardType: TextInputType.phone,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSizes.base),
 
                      CustomTextField(
                        controller: _emailController,
                        label: 'Email',
                        hintText: 'john@example.com',
                        prefixIcon: LucideIcons.mail,
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'Required';
                          if (!value.contains('@')) return 'Invalid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSizes.base),
 
                      CustomTextField(
                        controller: _subjectController,
                        label: 'Subject',
                        hintText: 'Brief summary of the issue',
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: AppSizes.base),
 
                      CustomTextField(
                        controller: _messageController,
                        label: 'Message',
                        hintText: 'Provide details about your issue...',
                        maxLines: 4,
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: AppSizes.base),
 
                      // Screenshot Picker
                      Text(
                        'Attachment (Optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : AppColors.textBody,
                        ),
                      ),
                      const SizedBox(height: AppSizes.xs),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        decoration: BoxDecoration(
                          color: hasScreenshot
                              ? AppColors.primary
                                  .withValues(alpha: isDark ? 0.10 : 0.05)
                              : (isDark
                                  ? Theme.of(context).scaffoldBackgroundColor
                                  : AppColors.surfaceVariant),
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusLg),
                          border: Border.all(
                            color: hasScreenshot
                                ? AppColors.primary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : AppColors.textDark
                                        .withValues(alpha: 0.08)),
                            width: hasScreenshot ? 1.4 : 1,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusLg),
                          child: InkWell(
                            onTap: _pickScreenshot,
                            borderRadius:
                                BorderRadius.circular(AppSizes.radiusLg),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSizes.md),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: hasScreenshot
                                          ? AppColors.primary
                                              .withValues(alpha: 0.12)
                                          : (isDark
                                              ? Colors.white12
                                              : Colors.white),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      hasScreenshot
                                          ? LucideIcons.image
                                          : LucideIcons.uploadCloud,
                                      color: hasScreenshot
                                          ? AppColors.primary
                                          : (isDark
                                              ? Colors.white54
                                              : AppColors.textMuted),
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: AppSizes.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hasScreenshot
                                              ? 'Screenshot Attached'
                                              : 'Upload Screenshot',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: hasScreenshot
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: hasScreenshot
                                                ? (isDark
                                                    ? Colors.white
                                                    : AppColors.textDark)
                                                : (isDark
                                                    ? Colors.white70
                                                    : AppColors.textBody),
                                          ),
                                        ),
                                        if (hasScreenshot) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            _screenshot!.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: isDark
                                                  ? Colors.white54
                                                  : AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (hasScreenshot)
                                    IconButton(
                                      icon: const Icon(LucideIcons.x,
                                          size: 18),
                                      onPressed: () =>
                                          setState(() => _screenshot = null),
                                      color: AppColors.error,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSizes.xl),
 
                      CustomButton(
                        label: 'Submit Request',
                        icon: LucideIcons.send,
                        onPressed:
                            _isSubmittingForm ? null : _submitSupportRequest,
                        isLoading: _isSubmittingForm,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.xxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportIntroCard extends StatelessWidget {
  const _SupportIntroCard({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  AppColors.primary.withValues(alpha: 0.22),
                  AppColors.primaryDark.withValues(alpha: 0.08),
                ]
              : [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.infoBg,
                ],
        ),
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              boxShadow: AppDecorations.primaryShadow(alpha: 0.2),
            ),
            child: const Icon(
              LucideIcons.headphones,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How can we help?',
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Reach our support team directly or send us the details below.',
                  style: TextStyle(
                    color: isDark ? Colors.white60 : AppColors.textMuted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickContactCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool isDark;
 
  const _QuickContactCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    required this.isDark,
  });
 
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSizes.radiusLg);
 
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: isDark ? 0.20 : 0.12),
            color.withValues(alpha: isDark ? 0.07 : 0.04),
          ],
        ),
        borderRadius: radius,
        border: Border.all(color: color.withValues(alpha: 0.25)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: color.withValues(alpha: 0.09),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: Colors.white, size: 19),
                    ),
                    const Spacer(),
                    Icon(
                      LucideIcons.arrowUpRight,
                      size: 18,
                      color: color.withValues(alpha: 0.7),
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.md),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: isDark ? Colors.white70 : color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
