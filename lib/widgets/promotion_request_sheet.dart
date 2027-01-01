import 'package:flutter/material.dart';

import '../services/promotion_request_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../utils/app_haptics.dart';
import 'explore_spotlight_banner.dart';
import 'mosaic_tile.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';

/// Opens the in-app form for a free Explore listing request.
Future<void> showPromotionRequestSheet(BuildContext context) {
  return showSquadSheet<void>(
    context: context,
    builder: (_) => const PromotionRequestSheet(),
  );
}

class PromotionRequestSheet extends StatefulWidget {
  const PromotionRequestSheet({super.key});

  @override
  State<PromotionRequestSheet> createState() => _PromotionRequestSheetState();
}

class _PromotionRequestSheetState extends State<PromotionRequestSheet> {
  static const List<String> _categories = <String>[
    'tech',
    'food',
    'fashion',
    'gaming',
    'events',
    'music',
    'creator',
    'sports',
    'community',
    'education',
    'business',
    'lifestyle',
  ];

  final TextEditingController _title = TextEditingController();
  final TextEditingController _desc = TextEditingController();
  final TextEditingController _link = TextEditingController();
  final TextEditingController _image = TextEditingController();
  final TextEditingController _contact = TextEditingController();
  String _category = '';
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _link.dispose();
    _image.dispose();
    _contact.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (_category.isEmpty) {
      setState(() => _error = 'Pick a category for your project.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await PromotionRequestService.instance.submit(
        title: _title.text,
        category: _category,
        desc: _desc.text,
        link: _link.text,
        image: _image.text,
        contact: _contact.text,
      );
      if (!mounted) return;
      final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
        context,
      );
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Request sent. Our team will review it soon.'),
        ),
      );
      AppHaptics.success();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        final String raw = error.toString().replaceFirst('Exception: ', '');
        _error = raw.contains('ArgumentError') ||
                raw.contains('Invalid argument')
            ? raw.replaceFirst(RegExp(r'^Invalid argument[^:]*: '), '')
            : raw.contains('offline') || raw.contains('network')
                ? 'You are offline. Check your connection and try again.'
                : raw.contains('PERMISSION_DENIED') || raw.contains('permission')
                    ? 'Could not send the request right now. Try again later.'
                    : 'Could not send your request. Check your connection and try again.';
      });
    }
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      counterText: '',
      counterStyle: const TextStyle(color: AppColors.textMuted, fontSize: 10.5),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
    int? maxLength,
    int minLines = 1,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.sentences,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !_sending,
            maxLength: maxLength,
            minLines: minLines,
            maxLines: maxLines,
            keyboardType: keyboardType,
            textCapitalization: capitalization,
            autocorrect: keyboardType == TextInputType.url ? false : true,
            onChanged: (_) => _clearError(),
            style: const TextStyle(
              fontFamily: AppFonts.body,
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            decoration: _decoration(hint),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            child: MosaicTile(
              borderRadius: AppRadii.sheet,
              accent: AppColors.cyanAccent,
              baseColor: AppColors.cardSurface,
              elevation: 3,
              mosaicOpacity: 0.45,
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'FREE PROMOTION',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.cyanAccent,
                                  fontSize: 10.5,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Request a listing',
                                style: textTheme.titleLarge?.copyWith(
                                  fontSize: 19,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: _sending
                              ? null
                              : () => Navigator.of(context).maybePop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textSecondary,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tell us about your project. Our team checks each request and posts it on Explore for free.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.42,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _field(
                      label: 'Project name',
                      controller: _title,
                      hint: 'e.g. Nairobi Beats',
                      maxLength: PromotionRequestService.maxTitle,
                      capitalization: TextCapitalization.words,
                    ),
                    const Text(
                      'CATEGORY',
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _categories.map((String cat) {
                        final bool on = _category == cat;
                        return GestureDetector(
                          onTap: _sending
                              ? null
                              : () => setState(() {
                                    _category = cat;
                                    _error = null;
                                  }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: on
                                  ? AppColors.cyanAccent.withValues(alpha: 0.18)
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              border: Border.all(
                                color: on
                                    ? AppColors.cyanAccent
                                    : Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Text(
                              cat,
                              style: TextStyle(
                                fontFamily: AppFonts.body,
                                color: on
                                    ? AppColors.cyanAccent
                                    : AppColors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    _field(
                      label: 'Short description',
                      controller: _desc,
                      hint: 'What does it offer and who is it for?',
                      maxLength: PromotionRequestService.maxDesc,
                      minLines: 2,
                      maxLines: 4,
                    ),
                    _field(
                      label: 'Link',
                      controller: _link,
                      hint: 'https://...',
                      maxLength: PromotionRequestService.maxLink,
                      keyboardType: TextInputType.url,
                      capitalization: TextCapitalization.none,
                    ),
                    _field(
                      label: 'Image link (optional)',
                      controller: _image,
                      hint: 'https://...jpg or .png',
                      maxLength: PromotionRequestService.maxImage,
                      keyboardType: TextInputType.url,
                      capitalization: TextCapitalization.none,
                    ),
                    _field(
                      label: 'Contact email or phone (optional)',
                      controller: _contact,
                      hint: 'So the team can reach you',
                      maxLength: PromotionRequestService.maxContact,
                      keyboardType: TextInputType.emailAddress,
                      capitalization: TextCapitalization.none,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.coralAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 6),
                    SquadPrimaryButton(
                      label: 'Send request',
                      icon: Icons.send_rounded,
                      height: 48,
                      isLoading: _sending,
                      onPressed: _sending ? null : _submit,
                    ),
                    const SizedBox(height: 10),
                    const Center(
                      child: Text(
                        'Prefer email? ${ExplorePromoContactCard.contactEmail}',
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
