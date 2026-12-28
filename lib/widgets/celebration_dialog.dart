import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import '../services/pulse_analytics_service.dart';
import '../providers/sync_provider.dart';
import '../theme/app_theme.dart';
import 'premium_gradient_card.dart';
import 'squad_button.dart';

class CelebrationDialog extends StatefulWidget {
  final Function(String) onNameSaved;
  const CelebrationDialog({super.key, required this.onNameSaved});

  @override
  State<CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<CelebrationDialog>
    with SingleTickerProviderStateMixin {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _taglineController = TextEditingController();
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.sheet),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: PremiumGradientCard(
              category: PremiumCardCategory.spotlightTeal,
              borderRadius: AppRadii.sheet,
              padding: const EdgeInsets.all(26),
              enablePressScale: false,
              shadowOpacity: 0.24,
              child: SingleChildScrollView(
                child: AnimatedSwitcher(
                  duration: AppMotion.reduceMotion(context)
                      ? Duration.zero
                      : AppMotion.medium,
                  child: _buildCurrentStep(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case 0:
        return _buildCongratsStep();
      case 1:
        return _buildProfileStep();
      case 2:
        return _buildScarcityStep();
      default:
        return const SizedBox();
    }
  }

  Widget _iconBadge(IconData icon, Color color) {
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Icon(icon, color: color, size: 34),
    );
  }

  Widget _buildCongratsStep() {
    return Column(
      key: const ValueKey(0),
      mainAxisSize: MainAxisSize.min,
      children: [
        _iconBadge(Icons.celebration_rounded, AppColors.iceCyan),
        const SizedBox(height: AppSpacing.lg),
        const Text(
          "WAVE SECURED!",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          "You're officially live and connected to the squad. That's big energy. ⚡",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.48,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 26),
        SquadPrimaryButton(
          label: "Let's go",
          trailingIcon: Icons.arrow_forward_rounded,
          onPressed: () => setState(() => _step = 1),
        ),
      ],
    );
  }

  Widget _buildProfileStep() {
    return Column(
      key: const ValueKey(1),
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          "CLAIM YOUR IDENTITY",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          "Let the squad know who's leading.",
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 22),
        _buildTextField(
          _nameController,
          "Pick a Nickname...",
          error: _nameError,
        ),
        const SizedBox(height: 14),
        _buildTextField(
          _taglineController,
          "Tagline: supp my bros...",
          icon: Icons.chat_bubble_outline_rounded,
        ),
        const SizedBox(height: 22),
        SquadPrimaryButton(
          label: "SAVE PROFILE 🚀",
          isLoading: _isVerifying,
          onPressed: _isVerifying ? null : _verifyAndSave,
        ),
      ],
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String hint, {
    String? error,
    IconData? icon,
  }) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        errorText: error,
        errorStyle: const TextStyle(color: AppColors.danger),
        prefixIcon: icon != null
            ? Icon(icon, size: 20, color: AppColors.cyanAccent)
            : null,
        filled: true,
        fillColor: AppColors.navySurface.withValues(alpha: 0.72),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
      ),
    );
  }

  bool _isVerifying = false;
  String? _nameError;

  void _verifyAndSave() async {
    final name = _nameController.text.trim();
    final tagline = _taglineController.text.trim();

    if (name.isEmpty) {
      setState(() => _nameError = "Handle required!");
      return;
    }

    setState(() => _isVerifying = true);
    final taken = await PulseAnalyticsService().isHandleTaken(name);

    if (taken) {
      setState(() {
        _isVerifying = false;
        _nameError = "Handle taken! Try another.";
      });
    } else {
      if (mounted) {
        context.read<SyncProvider>().updateProfile(
          handle: name,
          tagline: tagline,
          isFirstTime: true,
        );
      }
      setState(() => _step = 2);
    }
  }

  Widget _buildScarcityStep() {
    return Consumer<SyncProvider>(
      builder: (context, provider, child) {
        final code = provider.referralCode.isNotEmpty
            ? provider.referralCode
            : "...";
        return Column(
          key: const ValueKey(2),
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconBadge(Icons.auto_awesome_rounded, AppColors.amberSoft),
            const SizedBox(height: AppSpacing.md),
            const Text(
              "BUILD YOUR SQUAD! 🚀",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "Share your personal squad code with friends to grow our community network and feature your work in Spotlight!",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.navySurface.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(AppRadii.cardSmall),
                border: Border.all(
                  color: AppColors.cyanAccent.withValues(alpha: 0.34),
                ),
              ),
              child: Text(
                code,
                style: const TextStyle(
                  color: AppColors.cyanAccent,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              "Tell your bros to use this code when they join!",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SquadPrimaryButton(
              label: "SHARE SQUAD CODE",
              icon: Icons.ios_share_rounded,
              onPressed: () async {
                const link =
                    "https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk";
                Share.share(
                  "Yo! 🚀 Join the My Squad community and use my code [$code] to connect with us: $link",
                );
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }
}
