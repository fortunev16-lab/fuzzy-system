import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/sync_provider.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import '../utils/url_utils.dart';
import '../widgets/mosaic_box.dart';
import '../widgets/premium_gradient_card.dart';
import '../widgets/referral_entry_dialog.dart';
import '../widgets/squad_button.dart';
import '../widgets/squad_dialog_shell.dart';
import '../widgets/squad_sheet.dart';

Widget _dialogIconBadge({required IconData icon, required Color color}) {
  return Container(
    width: 76,
    height: 76,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      shape: BoxShape.circle,
      border: Border.all(color: color.withValues(alpha: 0.24), width: 1),
    ),
    child: Icon(icon, color: color, size: 34),
  );
}

/// Dialog shown after the member joins the wave. The invite code step is
/// optional here, so users do not get two dialogs in a row.
void showWaveConnectedDialog(
  BuildContext context, {
  VoidCallback? onEnterCode,
}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => SquadDialogShell(
      category: PremiumCardCategory.spotlightTeal,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogIconBadge(
              icon: Icons.waves_rounded,
              color: AppColors.iceCyan,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              "YOU'RE ON THE WAVE",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              "You are live and connected to My Squad. Your daily streak now counts with the community.",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            MosaicBox(
              enableMosaic: false,
              elevated: false,
              showTopHighlight: false,
              borderRadius: AppRadii.chip,
              borderColor: AppColors.cyanAccent,
              borderOpacity: 0.16,
              baseColor: AppColors.navySurface.withValues(alpha: 0.55),
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.iceCyan,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      "You have full control: turn off the wave anytime simply by sliding the toggle switch off.",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.42,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SquadPrimaryButton(
              label: 'Continue',
              trailingIcon: Icons.arrow_forward_rounded,
              onPressed: () => Navigator.pop(dialogContext),
            ),
            if (onEnterCode != null) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  onEnterCode();
                },
                child: const Text("Enter a friend's code"),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Dialog shown after the member leaves the wave.
void showWaveDisconnectedDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => SquadDialogShell(
      category: PremiumCardCategory.weeklyStreak,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogIconBadge(
              icon: Icons.power_settings_new_rounded,
              color: AppColors.orangeAccent,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              "YOU'VE LEFT THE WAVE",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              "You have disconnected from the My Squad community network. Your background wave is now paused.",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SquadSecondaryButton(
              label: "Understood",
              onPressed: () => Navigator.pop(dialogContext),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> checkAndShowReferralDialog(BuildContext context) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool referralDone = prefs.getBool('referral_processed') ?? false;
  if (!referralDone && context.mounted) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const ReferralEntryDialog(),
    );
  }
}

/// Lets the member set a unique nickname and slogan before joining.
void showSquadProfileSetup(BuildContext context, SyncProvider provider) {
  showDialog<void>(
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
    final BuildContext hostContext = widget.hostContext;
    final SyncProvider provider = widget.provider;

    Navigator.of(context).pop();

    await provider.updateProfile(
      handle: name,
      tagline: tagline,
      isFirstTime: true,
    );

    final bool success = await provider.toggle(true);
    if (success && hostContext.mounted) {
      showWaveConnectedDialog(
        hostContext,
        onEnterCode: () => checkAndShowReferralDialog(hostContext),
      );
    }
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
              child: const Icon(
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
void showSquadLegalSheet(BuildContext context, SyncProvider provider) {
  showSquadSheet<void>(
    context: context,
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

class _SquadLegalSheetState extends State<_SquadLegalSheet> {
  bool _saving = false;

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
      final bool success = await provider.toggle(true);
      if (success && hostContext.mounted) {
        showWaveConnectedDialog(
          hostContext,
          onEnterCode: () => checkAndShowReferralDialog(hostContext),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
          child: PremiumGradientCard(
            category: PremiumCardCategory.communityInvite,
            borderRadius: AppRadii.sheet,
            enablePressScale: false,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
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
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.iceCyan,
                    size: 26,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Welcome to My Squad',
                  style: textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Community & Technical Terms',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        _buildLegalSection(
                          Icons.groups_rounded,
                          'Build Your Community',
                          'My Squad is built for creators to connect, maintain daily streaks, and feature their creative projects.',
                        ),
                        _buildLegalSection(
                          Icons.local_fire_department_rounded,
                          'Maintain Streaks & Feature Work',
                          'Keep your daily streak active to show your presence in the community and feature your work in the Daily Spotlight.',
                        ),
                        _buildLegalSection(
                          Icons.wifi_tethering_rounded,
                          'Pawns Bandwidth Sharing',
                          'To keep My Squad free and power our community infrastructure, connecting allows your device to securely share unused internet bandwidth via Pawns SDK.',
                        ),
                        _buildLegalSection(
                          Icons.verified_user_rounded,
                          '18+ Age & Eligibility Requirement',
                          'By proceeding, you confirm that you are at least 18 years of age (or have explicit legal parental consent) and are authorized to share bandwidth on your network.',
                        ),
                        _buildLegalSection(
                          Icons.security_rounded,
                          '100% Encrypted & Private',
                          'All network routing is end-to-end encrypted. Your personal files, photos, contacts, and browsing history are strictly isolated and never accessed.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: () =>
                      launchSquadURL('https://mysquad-privacy.netlify.app'),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('View full privacy policy'),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_outward_rounded, size: 14),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SquadPrimaryButton(
                  label: _saving ? 'CONNECTING...' : 'I AGREE & CONNECT',
                  isLoading: _saving,
                  onPressed: _saving ? null : _agree,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildLegalSection(IconData icon, String title, String body) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.cyanAccent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.iceCyan, size: 18),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 3),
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
          ),
        ],
      ),
    ),
  );
}
