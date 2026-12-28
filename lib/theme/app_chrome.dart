import 'package:flutter/foundation.dart';

/// Small app-wide UI state for the navigation chrome.
///
/// Explore uses an immersive layout: the floating bottom dock tucks away while
/// the user scrolls down through content and returns on scroll up.
class AppChrome {
  const AppChrome._();

  static final ValueNotifier<bool> exploreDockCollapsed = ValueNotifier<bool>(
    false,
  );

  static void setExploreDockCollapsed(bool value) {
    if (exploreDockCollapsed.value != value) {
      exploreDockCollapsed.value = value;
    }
  }

  static void resetExploreDock() => setExploreDockCollapsed(false);

  /// Fires when the user taps the tab that is already open, so that page can
  /// scroll back to the top.
  static final ValueNotifier<int> tabReselectTick = ValueNotifier<int>(0);
  static int lastReselectedTab = 0;

  static void requestTabReselect(int index) {
    lastReselectedTab = index;
    tabReselectTick.value = tabReselectTick.value + 1;
  }
}
