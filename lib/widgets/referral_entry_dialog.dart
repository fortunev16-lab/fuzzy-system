import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import 'premium_gradient_card.dart';
import 'squad_button.dart';
import 'squad_dialog_shell.dart';

class ReferralEntryDialog extends StatefulWidget {
  const ReferralEntryDialog({super.key});

  @override
  State<ReferralEntryDialog> createState() => _ReferralEntryDialogState();
}

class _ReferralEntryDialogState extends State<ReferralEntryDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Size size = MediaQuery.sizeOf(context);
    final bool isLandscape = size.width > size.height || size.height < 500;

    return SquadDialogShell(
      category: PremiumCardCategory.spotlightTeal,
      padding: EdgeInsets.all(isLandscape ? AppSpacing.lg : 26),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                Icons.group_add_rounded,
                color: AppColors.iceCyan,
                size: isLandscape ? 28 : 34,
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.sm : AppSpacing.md),
            Text(
              'Enter squad code',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontSize: isLandscape ? 18 : 21,
              ),
            ),
            SizedBox(height: isLandscape ? 6 : AppSpacing.xs),
            Text(
              'Got a code from your bro? Enter it below to link up with the movement.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: isLandscape ? 12 : 13.5,
                height: 1.42,
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.md : AppSpacing.xl),
            TextField(
              controller: _codeController,
              enabled: !_isLoading,
              textAlign: TextAlign.center,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _isLoading ? null : _submit(),
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: isLandscape ? 16 : 19,
                letterSpacing: 4,
              ),
              decoration: InputDecoration(
                hintText: 'CODE123',
                hintStyle: TextStyle(
                  color: AppColors.textMuted.withValues(alpha: 0.8),
                  letterSpacing: 2,
                ),
                errorText: _error,
              ),
            ),
            SizedBox(height: isLandscape ? AppSpacing.md : AppSpacing.xl),
            SquadPrimaryButton(
              label: 'LINK SQUAD',
              isLoading: _isLoading,
              height: isLandscape ? 48 : 52,
              onPressed: _isLoading ? null : _submit,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _isLoading ? null : () => Navigator.pop(context),
              child: Text(
                "I don't have a code",
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final bool success =
        await PulseAnalyticsService().applyReferralCode(_codeController.text);
    if (!mounted) return;

    if (success) {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('referral_processed', true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Squad code linked. Welcome to the squad.'),
        ),
      );
      Navigator.pop(context);
    } else {
      setState(() {
        _isLoading = false;
        _error = 'Invalid code. Check with your bro!';
      });
    }
  }
}
