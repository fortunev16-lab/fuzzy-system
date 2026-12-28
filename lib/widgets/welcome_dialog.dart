import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_theme.dart';
import 'premium_gradient_card.dart';
import 'squad_button.dart';
import 'squad_dialog_shell.dart';

/// First-launch welcome card: one short message, one primary button and an
/// optional invite action. It never auto-advances.
class PulseWelcomeDialog extends StatelessWidget {
  final VoidCallback onProceed;
  final String referralCode;

  const PulseWelcomeDialog({
    super.key,
    required this.onProceed,
    required this.referralCode,
  });

  void _shareWithSquad() {
    final String message =
        "Join me on My Squad. Use my code: $referralCode.\n\n"
        "Download: https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk";
    Share.share(message);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Size size = MediaQuery.sizeOf(context);
    final bool isLandscape = size.width > size.height || size.height < 500;

    return SquadDialogShell(
      category: PremiumCardCategory.communityInvite,
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? AppSpacing.xl : 26,
        vertical: isLandscape ? 18 : 26,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(isLandscape ? 10 : AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.cyanAccent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.cyanAccent.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.iceCyan,
                size: isLandscape ? 28 : 34,
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.sm : AppSpacing.md),
            Text(
              'Welcome to My Squad',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontSize: isLandscape ? 20 : 22,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Keep a daily streak, share your projects, and build a squad with your friends.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: isLandscape ? 12.5 : 13.5,
                height: 1.45,
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.md : AppSpacing.lg),
            SquadPrimaryButton(
              label: 'Get started',
              trailingIcon: Icons.arrow_forward_rounded,
              height: isLandscape ? 48 : 52,
              onPressed: onProceed,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              onPressed: _shareWithSquad,
              icon: const Icon(Icons.ios_share_rounded, size: 16),
              label: Text(
                'Invite a friend',
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
