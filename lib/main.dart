import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_info.dart';
import 'providers/sync_provider.dart';
import 'services/app_sounds.dart';
import 'services/payload_service.dart';
import 'services/notification_service.dart';
import 'services/pulse_analytics_service.dart';
import 'services/quest_service.dart';
import 'services/squad_service.dart';
import 'dialogs/squad_dialogs.dart';
import 'screens/dashboard_screen.dart';
import 'screens/discovery_screen.dart';
import 'widgets/sliding_background.dart';
import 'widgets/mysquad_splash.dart';
import 'widgets/leaderboard_sheet.dart';
import 'widgets/membership_card.dart';
import 'widgets/mosaic_bottom_nav.dart';
import 'widgets/app_feedback_sheet.dart';
import 'widgets/bento_action_tile.dart';
import 'widgets/mosaic_tile.dart';
import 'widgets/squad_sheet.dart';
import 'widgets/offline_chip.dart';
import 'widgets/theme_picker_sheet.dart';
import 'widgets/weekly_streak_calendar.dart';
import 'widgets/welcome_dialog.dart';
import 'widgets/tactile.dart';
import 'utils/url_utils.dart';

import 'package:flutter/services.dart';
import 'theme/app_chrome.dart';
import 'theme/app_palette.dart';
import 'theme/app_theme.dart';
import 'theme/app_typography.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppFontLicenses();

  // Draw edge to edge. Native code in MainActivity hides the phone's bottom
  // navigation bar and re-hides it after any reveal. The status bar stays.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);

  // Load the saved app palette before the first frame, so the app opens in
  // the theme the user picked.
  try {
    await AppPaletteController.instance.load();
  } catch (_) {}

  // Load the saved sound choice before the first frame.
  try {
    await AppSounds.instance.load();
  } catch (_) {}

  // Friendly error view in place of the plain grey box when a widget fails.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: AppColors.deepNavy,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: AppColors.textSecondary,
              size: 28,
            ),
            SizedBox(height: 8),
            Text(
              'Something went wrong on this part of the screen.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  };

  try {
    await Firebase.initializeApp();
    try {
      FirebaseDatabase.instance.setPersistenceEnabled(true);
    } catch (_) {}
  } catch (e) {
    debugPrint(
      "SYSLOG: Application Context: Service node initialization deferred: $e",
    );
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => SyncProvider(),
      child: const MySquadApp(),
    ),
  );

  NotificationService().init().catchError(
        (e) => debugPrint(
          "SYSLOG: Application Context: Notification node initialization exception: $e",
        ),
      );
}

class MySquadApp extends StatelessWidget {
  const MySquadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppPalette>(
      valueListenable: AppPaletteController.instance,
      builder: (BuildContext context, AppPalette palette, Widget? child) {
        return MaterialApp(
          title: 'My Squad',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          builder: (context, child) => AppPaletteScope(
            controller: AppPaletteController.instance,
            child: PaletteRebuilder(
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: AppTheme.systemOverlayStyle,
                // Keep large system text from breaking the dense mosaic layouts.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          home: const Initializer(),
        );
      },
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
    final bool reduce = AppMotion.reduceMotion(context);
    final Widget child = (!_splashDone || (!ready && !_forceReady))
        ? MySquadSplash(
            key: const ValueKey('squad-splash'),
            onComplete: () {
              // Keep the fallback timer alive. If the sync provider stalls
              // (for example offline), the app still opens once the timer
              // fires.
              if (mounted) setState(() => _splashDone = true);
            },
          )
        : const MainContainer(key: ValueKey('squad-main'));
    // Handoff from the splash into the Hub: the splash fades away first, then
    // the Hub settles in from a slight scale. No long double exposure.
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 560),
      transitionBuilder: (child, animation) {
        if (child.key == const ValueKey('squad-main')) {
          final Animation<double> enter = CurvedAnimation(
            parent: animation,
            curve: const Interval(0.32, 1.0, curve: Curves.easeOutCubic),
          );
          return FadeTransition(
            opacity: enter,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.985, end: 1.0).animate(enter),
              child: child,
            ),
          );
        }
        final Animation<double> leave = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.40, 1.0, curve: Curves.easeInCubic),
        );
        return FadeTransition(
          opacity: leave,
          child: ScaleTransition(
            scale: Tween<double>(begin: 1.0, end: 0.97).animate(leave),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class MainContainer extends StatefulWidget {
  const MainContainer({super.key});
  @override
  State<MainContainer> createState() => MainContainerState();
}

class MainContainerState extends State<MainContainer>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  int _tabDirection = 1;
  final PageController _pageController = PageController();
  late final AnimationController _tabController;
  late final Animation<double> _tabCurve;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
      value: 1.0,
    );
    _tabCurve = CurvedAnimation(
      parent: _tabController,
      curve: AppMotion.easeOut,
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstLaunch();
      PulseAnalyticsService().updateOnlineStatus(true);
      unawaited(QuestService.instance.ensureStarted());
      unawaited(_recordSquadCheckIn());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PulseAnalyticsService().updateOnlineStatus(true);
      unawaited(QuestService.instance.ensureStarted());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      PulseAnalyticsService().updateOnlineStatus(false);
    }
  }

  /// Keeps the shared squad streak and weekly goal fresh on every app open.
  Future<void> _recordSquadCheckIn() async {
    try {
      final SyncProvider provider = Provider.of<SyncProvider>(
        context,
        listen: false,
      );
      // Wait for the saved handle and streak before writing them to a squad.
      for (int i = 0; i < 20 && !provider.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!provider.isReady) return;
      final String uid = await PulseAnalyticsService().getDeviceId();
      await SquadService.instance.recordDailyCheckIn(
        uid: uid,
        handle: provider.handle,
        streak: provider.streak,
      );
    } catch (error) {
      debugPrint('SYSLOG: Startup squad check-in skipped: $error');
    }
  }

  void _checkFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final bool welcomeDone = prefs.getBool('welcome_shown_v1') ?? false;

    if (!welcomeDone && mounted) {
      final String code = Provider.of<SyncProvider>(
        context,
        listen: false,
      ).referralCode;
      if (!mounted) return;
      showSquadDialog<void>(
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
    if (index == _currentIndex) {
      // Tapping the open tab scrolls that page back to the top.
      AppChrome.requestTabReselect(index);
      return;
    }
    final bool reduce = AppMotion.reduceMotion(context);
    // Direction decides which side the new page arrives from.
    _tabDirection = index > _currentIndex ? 1 : -1;
    setState(() => _currentIndex = index);
    AppChrome.currentTab.value = index;
    // Jump straight to the target tab (no long multi-page slide) and let the
    // page enter with a directional slide, fade and subtle scale. Swiping
    // still uses the PageView gesture.
    _pageController.jumpToPage(index);
    if (!reduce) _tabController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0 &&
          !Provider.of<SyncProvider>(context).isInitializing,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // Back on any other tab returns to the Hub first.
        if (_currentIndex != 0) {
          changePage(0);
        } else {
          PayloadService().minimizeApp();
        }
      },
      child: SlidingBackground(
        child: Scaffold(
          extendBody: true,
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              AnimatedBuilder(
                animation: _tabCurve,
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) {
                    if (index != 1) AppChrome.resetExploreDock();
                    if (index != _currentIndex) {
                      _tabDirection = index > _currentIndex ? 1 : -1;
                      setState(() => _currentIndex = index);
                      AppChrome.currentTab.value = index;
                    }
                  },
                  children: [
                    DashboardPage(
                      key: const ValueKey<String>('hub'),
                      onOpenLeaderboard: () => changePage(2),
                      onOpenProfile: () => changePage(3),
                    ),
                    const DiscoveryPage(key: ValueKey<String>('explore')),
                    const LeaderboardPage(key: ValueKey<String>('squad')),
                    const ProfilePage(key: ValueKey<String>('me')),
                  ],
                ),
                builder: (context, child) {
                  // Keep the wrapper tree stable so the PageView state (and its
                  // current page) is never rebuilt while the transition ends.
                  // New page slides in from the travel direction, fades in and
                  // settles from 0.97 to 1.0 scale.
                  final double t = _tabCurve.value;
                  final double dx = (1 - t) * 28 * _tabDirection;
                  return Opacity(
                    opacity: 0.35 + 0.65 * t,
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: Transform.scale(
                        scale: 0.97 + 0.03 * t,
                        child: child,
                      ),
                    ),
                  );
                },
              ),
              const Positioned(top: 0, left: 0, right: 0, child: OfflineChip()),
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
    return MosaicBottomNav(
      currentIndex: _currentIndex,
      onSelect: changePage,
      dense: isLandscape,
      destinations: const [
        MosaicNavDestination(
          icon: Icons.grid_view_outlined,
          activeIcon: Icons.grid_view_rounded,
          label: 'Hub',
        ),
        MosaicNavDestination(
          icon: Icons.explore_outlined,
          activeIcon: Icons.explore_rounded,
          label: 'Explore',
        ),
        MosaicNavDestination(
          icon: Icons.stars_outlined,
          activeIcon: Icons.stars_rounded,
          label: 'Squad',
        ),
        MosaicNavDestination(
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Me',
        ),
      ],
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
    return const SafeArea(bottom: false, child: LeaderboardSheet());
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 68,
      color: Colors.white.withValues(alpha: 0.06),
    );
  }
}

class _ProfilePageState extends State<ProfilePage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    AppChrome.tabReselectTick.addListener(_onTabReselect);
  }

  void _onTabReselect() {
    if (AppChrome.lastReselectedTab != 3) return;
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.medium,
      curve: AppMotion.easeOut,
    );
  }

  @override
  void dispose() {
    AppChrome.tabReselectTick.removeListener(_onTabReselect);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<SyncProvider>();
    final AppPalette palette = AppPaletteScope.of(context);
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
                  Column(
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
                  const SizedBox(height: AppSpacing.lg),
                  MembershipCard(
                    handle: provider.handle,
                    referralCode: provider.referralCode,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const WeeklyStreakCalendar(),
                  const SizedBox(height: AppSpacing.sectionSpace),
                  Text(
                    'PREFERENCES',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MosaicTile(
                    padding: EdgeInsets.zero,
                    borderRadius: AppRadii.card,
                    elevation: 1,
                    accent: AppColors.cyanAccent,
                    child: Column(
                      children: [
                        _buildThemeRow(palette),
                        const _SettingsDivider(),
                        _buildSoundRow(),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sectionSpace),
                  Text(
                    'LEGAL & SUPPORT',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _buildLegalGrid(),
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
                          'Version $kAppVersion ($kAppBuild) · Made for the community',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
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

  Widget _buildThemeRow(AppPalette palette) {
    return _buildSettingTile(
      icon: Icons.palette_rounded,
      iconBg: AppColors.cyanAccent,
      title: 'Theme',
      subtitle: '${palette.label} · Tap to change app colours',
      onTap: () => showThemePickerSheet(context),
      trailing: Container(
        width: 46,
        height: 24,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: palette.background,
          ),
          border: Border.all(
            color: palette.accent.withValues(alpha: 0.55),
            width: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildSoundRow() {
    return _buildSettingTile(
      icon: Icons.volume_up_rounded,
      iconBg: AppColors.mintAccent,
      title: 'Sound effects',
      subtitle: 'Soft cues for joins, saves and alerts',
      onTap: AppSounds.instance.toggle,
      trailing: ValueListenableBuilder<bool>(
        valueListenable: AppSounds.instance.enabled,
        builder: (context, on, _) => Switch(
          value: on,
          onChanged: (bool value) => AppSounds.instance.setEnabled(value),
        ),
      ),
    );
  }

  /// Two rows of compact mosaic tiles for the legal and support links.
  Widget _buildLegalGrid() {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: BentoActionTile(
                  icon: Icons.shield_rounded,
                  accent: AppColors.purpleAccent,
                  title: 'Privacy policy',
                  titleSize: 14.5,
                  subtitle: 'How we protect your data',
                  mosaicVariant: 2,
                  mosaicOpacity: 0.40,
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  semanticLabel: 'Privacy policy',
                  onTap: () => launchSquadURL(
                    "https://mysquad-privacy.netlify.app",
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: BentoActionTile(
                  icon: Icons.gavel_rounded,
                  accent: AppColors.cyanAccent,
                  title: 'Terms of use',
                  titleSize: 14.5,
                  subtitle: 'Community and technical rules',
                  mosaicVariant: 4,
                  mosaicOpacity: 0.40,
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  semanticLabel: 'Terms of use',
                  onTap: () => showTermsSheet(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: BentoActionTile(
                  icon: Icons.rate_review_rounded,
                  accent: AppColors.mintAccent,
                  title: 'Send feedback',
                  titleSize: 14.5,
                  subtitle: 'Tell us what to fix or add',
                  mosaicVariant: 5,
                  mosaicOpacity: 0.40,
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  semanticLabel: 'Send feedback',
                  onTap: () => showAppFeedbackSheet(context),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: BentoActionTile(
                  icon: Icons.help_outline_rounded,
                  accent: AppColors.skyAccent,
                  title: 'Help by email',
                  titleSize: 14.5,
                  subtitle: "We'd love to hear from you",
                  mosaicVariant: 1,
                  mosaicOpacity: 0.40,
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  semanticLabel: 'Help by email',
                  onTap: () => launchSquadURL(
                    createMailtoUri(
                      recipient: 'my.squad.global@gmail.com',
                      subject: 'Help & Feedback',
                    ).toString(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required Color iconBg,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return TactilePressable(
      onTap: onTap,
      enabled: onTap != null,
      spec: TactileSpec.subtle,
      builder: (BuildContext context, double press) {
        return ColoredBox(
          color: Colors.white.withValues(alpha: 0.045 * press),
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
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (trailing != null)
                  trailing
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 20,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
