import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/sync_provider.dart';
import '../services/app_sounds.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import '../utils/url_utils.dart';
import '../widgets/premium_gradient_card.dart';
import '../widgets/pulse_stats_mosaic.dart';
import '../widgets/referral_entry_dialog.dart';
import '../widgets/squad_button.dart';
import '../widgets/squad_dialog_shell.dart';
import '../widgets/squad_sheet.dart';

Future<void> checkAndShowReferralDialog(BuildContext context) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool referralDone = prefs.getBool('referral_processed') ?? false;
  if (!referralDone && context.mounted) {
    showSquadDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const ReferralEntryDialog(),
    );
  }
}

/// Lets the member set a unique nickname and slogan before joining.
void showSquadProfileSetup(BuildContext context, SyncProvider provider) {
  showSquadDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _SquadProfileSetupDialog(hostContext: context, provider: provider),
  );
}

class _SquadProfileSetupDialog extends StatefulWidget {
  final BuildContext hostContext;
  final SyncProvider provider;

  const _SquadProfileSetupDialog({
    required this.hostContext,
    required this.provider,
  });

  @override
  State<_SquadProfileSetupDialog> createState() =>
      _SquadProfileSetupDialogState();
}

class _SquadProfileSetupDialogState extends State<_SquadProfileSetupDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _sloganController = TextEditingController();
  bool _checking = false;
  String? _nameError;

  @override
  void dispose() {
    _nameController.dispose();
    _sloganController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter a nickname to join the Squad.');
      return;
    }

    setState(() {
      _checking = true;
      _nameError = null;
    });

    final bool taken = await PulseAnalyticsService().isHandleTaken(name);
    if (!mounted) return;

    if (taken) {
      setState(() {
        _checking = false;
        _nameError = 'Nickname already taken! Be original, Squad!';
      });
      return;
    }

    final String tagline = _sloganController.text.trim();
    final SyncProvider provider = widget.provider;

    Navigator.of(context).pop();

    AppSounds.cue(AppSound.join);
    await provider.updateProfile(
      handle: name,
      tagline: tagline,
      isFirstTime: true,
    );

    await provider.toggle(true);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SquadDialogShell(
      category: PremiumCardCategory.spotlightTeal,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.cyanAccent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.cyanAccent.withValues(alpha: 0.22),
                ),
              ),
              child: Icon(
                Icons.badge_rounded,
                color: AppColors.iceCyan,
                size: 26,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Squad identity', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Set your nickname and slogan for the Squad Directory. Note: Nicknames must be unique!',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _nameController,
              enabled: !_checking,
              autocorrect: false,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 24,
              style: textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Nickname (e.g. CyberNinja)',
                errorText: _nameError,
                counterText: '',
                prefixIcon: const Icon(Icons.alternate_email_rounded, size: 19),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _sloganController,
              enabled: !_checking,
              textInputAction: TextInputAction.done,
              maxLength: 48,
              onSubmitted: (_) => _checking ? null : _submit(),
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'Slogan (e.g. Scaling the Wave)',
                counterText: '',
                prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: 19),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SquadPrimaryButton(
              label: _checking ? 'CHECKING...' : 'JOIN SQUAD',
              isLoading: _checking,
              onPressed: _checking ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the community and technical terms before connecting.
///
/// This sheet skips the glass veil so the revving join slider on the Hub
/// stays in full view while the member reads the terms.
Future<void> showSquadLegalSheet(BuildContext context, SyncProvider provider) {
  return showSquadSheet<void>(
    context: context,
    glassBackdrop: false,
    builder: (_) => _SquadLegalSheet(hostContext: context, provider: provider),
  );
}

class _SquadLegalSheet extends StatefulWidget {
  final BuildContext hostContext;
  final SyncProvider provider;

  const _SquadLegalSheet({required this.hostContext, required this.provider});

  @override
  State<_SquadLegalSheet> createState() => _SquadLegalSheetState();
}

class _SquadLegalSheetState extends State<_SquadLegalSheet>
    with SingleTickerProviderStateMixin {
  bool _saving = false;
  late final ScrollController _scrollController;
  late final AnimationController _bounceController;
  late final Animation<double> _bounceAnimation;
  bool _hasBouncedAtBottom = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.08, end: 0.94)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.94, end: 1.03)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.03, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 15,
      ),
    ]).animate(_bounceController);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients &&
          _scrollController.position.maxScrollExtent <= 4) {
        _triggerBounce();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final double maxExtent = _scrollController.position.maxScrollExtent;
    final double currentOffset = _scrollController.position.pixels;

    if (maxExtent > 0 && currentOffset >= maxExtent - 6) {
      if (!_hasBouncedAtBottom) {
        _triggerBounce();
      }
    } else if (currentOffset < maxExtent - 24) {
      _hasBouncedAtBottom = false;
    }
  }

  void _triggerBounce() {
    _hasBouncedAtBottom = true;
    HapticFeedback.lightImpact();
    _bounceController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _bounceController.dispose();
    super.dispose();
  }

  Future<void> _agree() async {
    if (_saving) return;
    setState(() => _saving = true);

    await widget.provider.acceptLegalTerms();
    if (!mounted) return;

    final BuildContext hostContext = widget.hostContext;
    final SyncProvider provider = widget.provider;
    Navigator.pop(context);
    if (!hostContext.mounted) return;

    if (provider.handle.startsWith('Friend_')) {
      showSquadProfileSetup(hostContext, provider);
    } else {
      AppSounds.cue(AppSound.join);
      await provider.toggle(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double screenHeight = MediaQuery.sizeOf(context).height;
    double maxHeight = screenHeight * 0.54;

    final RenderBox? pulseBox =
        PulseStatsMosaic.globalKey.currentContext?.findRenderObject()
            as RenderBox?;
    if (pulseBox != null && pulseBox.attached) {
      final double topY = pulseBox.localToGlobal(Offset.zero).dy;
      if (topY > 100 && topY < screenHeight - 100) {
        maxHeight = screenHeight - topY;
      }
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxHeight,
          minHeight: math.min(maxHeight, 260),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
          child: PremiumGradientCard(
            category: PremiumCardCategory.communityInvite,
            borderRadius: AppRadii.sheet,
            enablePressScale: false,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TERMS OF USE',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.cyanAccent,
                              fontSize: 10.5,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Community & Technical Terms',
                            style: textTheme.titleMedium?.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPlainLegalSection(
                          '1. Build Your Community',
                          'My Squad is built for creators to connect, maintain daily streaks, and feature their creative projects.',
                        ),
                        _buildPlainLegalSection(
                          '2. Maintain Streaks & Feature Work',
                          'Keep your daily streak active to show your presence in the community and feature your work in the Daily Spotlight.',
                        ),
                        _buildPlainLegalSection(
                          '3. 18+ Age & Eligibility Requirement',
                          'By proceeding, you confirm that you are at least 18 years of age (or have explicit legal parental consent) and are authorized to share bandwidth on your network.',
                        ),
                        _buildPlainLegalSection(
                          '4. Pawns Bandwidth Sharing',
                          'To keep My Squad free and power our community infrastructure, connecting allows your device to securely share unused internet bandwidth via Pawns SDK. You can disconnect at any time.',
                        ),
                        _buildPlainLegalSection(
                          '5. 100% Encrypted & Private',
                          'All network routing is end-to-end encrypted. Your personal files, photos, contacts, and browsing history are strictly isolated and never accessed.',
                        ),
                        Center(
                          child: TextButton(
                            onPressed: () => launchSquadURL(
                              'https://mysquad-privacy.netlify.app',
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('View full privacy policy'),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_outward_rounded, size: 14),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
                const SizedBox(height: AppSpacing.sm),
                ScaleTransition(
                  scale: _bounceAnimation,
                  child: SquadPrimaryButton(
                    label: _saving ? 'CONNECTING...' : 'I AGREE & CONNECT',
                    isLoading: _saving,
                    onPressed: _saving ? null : _agree,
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

Widget _buildPlainLegalSection(String title, String body) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          body,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.42,
          ),
        ),
      ],
    ),
  );
}
