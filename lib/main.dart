import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'providers/sync_provider.dart';
import 'services/payload_service.dart';
import 'services/notification_service.dart';
import 'services/pulse_analytics_service.dart';
import 'dialogs/squad_dialogs.dart';
import 'screens/dashboard_screen.dart';
import 'screens/discovery_screen.dart';
import 'widgets/sliding_background.dart';
import 'widgets/mysquad_splash.dart';
import 'widgets/leaderboard_sheet.dart';
import 'widgets/welcome_dialog.dart';
import 'widgets/premium_gradient_card.dart';
import 'widgets/squad_button.dart';
import 'utils/url_utils.dart';

import 'package:flutter/services.dart';
import 'theme/app_chrome.dart';
import 'theme/app_theme.dart';
import 'theme/app_typography.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppFontLicenses();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);

  try {
    await Firebase.initializeApp();
    try {
      FirebaseDatabase.instance.setPersistenceEnabled(true);
    } catch (_) {}
  } catch (e) {
    debugPrint(
        "SYSLOG: Application Context: Service node initialization deferred: $e");
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => SyncProvider(),
      child: const MySquadApp(),
    ),
  );

  NotificationService().init().catchError((e) => debugPrint(
      "SYSLOG: Application Context: Notification node initialization exception: $e"));
}

class MySquadApp extends StatelessWidget {
  const MySquadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Squad',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemOverlayStyle,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const Initializer(),
    );
  }
}

class Initializer extends StatefulWidget {
  const Initializer({super.key});

  @override
  State<Initializer> createState() => _InitializerState();
}

class _InitializerState extends State<Initializer> {
  bool _splashDone = false;
  bool _forceReady = false;
  Timer? _fallbackTimer;

  @override
  void initState() {
    super.initState();
    // Never hold the splash longer than 4 seconds if init stalls.
    _fallbackTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _forceReady = true);
    });
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = context.select<SyncProvider, bool>((p) => p.isReady);
    if (!_splashDone || (!ready && !_forceReady)) {
      return MySquadSplash(
        onComplete: () {
          _fallbackTimer?.cancel();
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }
    return const MainContainer();
  }
}

class MainContainer extends StatefulWidget {
  const MainContainer({super.key});
  @override
  State<MainContainer> createState() => MainContainerState();
}

class MainContainerState extends State<MainContainer>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstLaunch();
      PulseAnalyticsService().updateOnlineStatus(true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PulseAnalyticsService().updateOnlineStatus(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      PulseAnalyticsService().updateOnlineStatus(false);
    }
  }

  void _checkFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final bool welcomeDone = prefs.getBool('welcome_shown_v1') ?? false;

    if (!welcomeDone && mounted) {
      final String code =
          Provider.of<SyncProvider>(context, listen: false).referralCode;
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PulseWelcomeDialog(
          referralCode: code,
          onProceed: () async {
            Navigator.pop(dialogContext);
            final p = await SharedPreferences.getInstance();
            await p.setBool('welcome_shown_v1', true);
          },
        ),
      );
    } else {
      if (!mounted) return;
      final provider = Provider.of<SyncProvider>(context, listen: false);
      if (provider.isActive) {
        checkAndShowReferralDialog(context);
      }
    }
  }

  void changePage(int index) {
    AppChrome.resetExploreDock();
    setState(() {
      _currentIndex = index;
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !Provider.of<SyncProvider>(context).isInitializing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          PayloadService().minimizeApp();
        }
      },
      child: SlidingBackground(
        pageController: _pageController,
        child: Scaffold(
          extendBody: true,
          backgroundColor: Colors.transparent,
          body: PageView(
            controller: _pageController,
            onPageChanged: (index) {
              if (index != 1) AppChrome.resetExploreDock();
              setState(() => _currentIndex = index);
            },
            children: const [
              DashboardPage(),
              DiscoveryPage(),
              LeaderboardPage(),
              ProfilePage(),
            ],
          ),
          bottomNavigationBar: ValueListenableBuilder<bool>(
            valueListenable: AppChrome.exploreDockCollapsed,
            child: _buildPremiumNavBar(),
            builder: (context, collapsed, child) {
              final bool reduce = AppMotion.reduceMotion(context);
              return IgnorePointer(
                ignoring: collapsed,
                child: AnimatedSlide(
                  offset: collapsed ? const Offset(0, 1.6) : Offset.zero,
                  duration: reduce ? Duration.zero : AppMotion.medium,
                  curve: AppMotion.easeOut,
                  child: AnimatedOpacity(
                    opacity: collapsed ? 0 : 1,
                    duration: reduce ? Duration.zero : AppMotion.fast,
                    child: child,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumNavBar() {
    final bool isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final bool reduce = AppMotion.reduceMotion(context);
    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: isLandscape ? 6 : 10),
      child: Container(
        margin: EdgeInsets.symmetric(
          horizontal: isLandscape ? 56 : 16,
        ),
        height: isLandscape ? 58 : 68,
        decoration: BoxDecoration(
          color: const Color(0xFF0B1220).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(isLandscape ? 24 : 28),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.09),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 28,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: AppColors.cyanAccent.withValues(alpha: 0.06),
              blurRadius: 20,
              spreadRadius: -4,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isLandscape ? 24 : 28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Expanded(
                        child: _buildNavItem(0, Icons.grid_view_rounded,
                            Icons.grid_view_outlined, "Hub", reduce)),
                    Expanded(
                        child: _buildNavItem(1, Icons.explore_rounded,
                            Icons.explore_outlined, "Explore", reduce)),
                    Expanded(
                        child: _buildNavItem(2, Icons.stars_rounded,
                            Icons.stars_outlined, "Squad", reduce)),
                    Expanded(
                        child: _buildNavItem(3, Icons.person_rounded,
                            Icons.person_outline_rounded, "Me", reduce)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData activeIcon,
    IconData inactiveIcon,
    String label,
    bool reduce,
  ) {
    final bool isActive = _currentIndex == index;
    final bool isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return Semantics(
      selected: isActive,
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () => changePage(index),
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: reduce ? Duration.zero : AppMotion.medium,
                curve: AppMotion.easeOut,
                width: isActive ? (isLandscape ? 52 : 58) : 44,
                height: isLandscape ? 28 : 30,
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.cyanAccent.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: reduce ? Duration.zero : AppMotion.fast,
                    child: Icon(
                      isActive ? activeIcon : inactiveIcon,
                      key: ValueKey<bool>(isActive),
                      color:
                          isActive ? AppColors.cyanAccent : AppColors.textMuted,
                      size: isLandscape ? 19 : 21,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: reduce ? Duration.zero : AppMotion.fast,
                style: TextStyle(
                  color: isActive ? AppColors.textPrimary : AppColors.textMuted,
                  fontSize: isLandscape ? 10 : 11,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0.1,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return const SafeArea(
      bottom: false,
      child: LeaderboardSheet(),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<SyncProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool compact = MediaQuery.sizeOf(context).width < 360;
    final double gutter = compact ? AppSpacing.pageXCompact : AppSpacing.pageX;
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return PrimaryScrollController(
      controller: _scrollController,
      child: SafeArea(
        bottom: false,
        child: Scrollbar(
          controller: _scrollController,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                AppSpacing.md,
                gutter,
                bottomInset + AppSpacing.navClearance + AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ACCOUNT',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.cyanAccent,
                                fontSize: 11,
                                letterSpacing: 1.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('Profile', style: textTheme.headlineLarge),
                          ],
                        ),
                      ),
                      SquadIconButton(
                        icon: Icons.edit_rounded,
                        onPressed: () =>
                            showSquadProfileSetup(context, provider),
                        tooltip: 'Edit profile',
                        background:
                            AppColors.surfaceRaised.withValues(alpha: 0.85),
                        borderColor: AppColors.glassBorder,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _buildMembershipCard(provider),
                  const SizedBox(height: AppSpacing.sm),
                  _buildStatsRow(provider),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'SETTINGS',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border:
                          Border.all(color: AppColors.glassBorder, width: 1),
                    ),
                    child: Column(
                      children: [
                        _buildSettingTile(
                          icon: Icons.shield_rounded,
                          iconBg: AppColors.purpleAccent,
                          title: 'Privacy Hub',
                          subtitle: 'Zero-knowledge encryption',
                          onTap: () => launchSquadURL(
                              "https://mysquad-privacy.netlify.app"),
                        ),
                        Divider(
                          height: 1,
                          indent: 68,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                        _buildSettingTile(
                          icon: Icons.help_outline_rounded,
                          iconBg: AppColors.skyAccent,
                          title: 'Help & feedback',
                          subtitle: "We'd love to hear from you",
                          onTap: () => launchSquadURL(createMailtoUri(
                            recipient: 'my.squad.global@gmail.com',
                            subject: 'Help & Feedback',
                          ).toString()),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'My Squad',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'v1.0 · Made with 💙 for the community',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted.withValues(alpha: 0.8),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMembershipCard(SyncProvider provider) {
    return PremiumGradientCard(
      category: PremiumCardCategory.art,
      waveVariant: 0,
      borderRadius: AppRadii.hero,
      padding: EdgeInsets.zero,
      enablePressScale: false,
      shadowOpacity: 0.22,
      child: SizedBox(
        height: 208,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              right: -80,
              top: -60,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.roseSoft.withValues(alpha: 0.50),
                        AppColors.magentaAccent.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -70,
              bottom: -90,
              child: IgnorePointer(
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.cyanAccent.withValues(alpha: 0.28),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SQUAD ELITE',
                            style: TextStyle(
                              color: AppColors.iceCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.0,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'MEMBERSHIP CARD',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: const Icon(
                          Icons.sensors_rounded,
                          color: AppColors.iceCyan,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    provider.handle.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.key_rounded,
                              color: AppColors.mintAccent,
                              size: 12,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              provider.referralCode.isNotEmpty
                                  ? provider.referralCode
                                  : '12_016',
                              style: const TextStyle(
                                color: AppColors.mintAccent,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'SINCE 2026',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(SyncProvider provider) {
    return Row(
      children: [
        Expanded(
          child: _buildStatPill(
            Icons.local_fire_department_rounded,
            AppColors.coralAccent,
            '${provider.streak}',
            'DAY STREAK',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatPill(
            Icons.groups_rounded,
            AppColors.cyanAccent,
            '${provider.memberCount}',
            'MEMBERS',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatPill(
            Icons.public_rounded,
            AppColors.mintAccent,
            '${provider.kenyaMemberCount}',
            'KENYA 🇰🇪',
          ),
        ),
      ],
    );
  }

  Widget _buildStatPill(
      IconData icon, Color color, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.cardSurface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppRadii.cardSmall),
        border: Border.all(color: AppColors.glassBorder, width: 1),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required Color iconBg,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: iconBg.withValues(alpha: 0.24)),
                ),
                child: Icon(icon, color: iconBg, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
