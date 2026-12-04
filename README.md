# My Squad 🚀

[![Flutter](https://img.shields.io/badge/Flutter-3.22+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)](https://android.com)
[![Version](https://img.shields.io/badge/Version-v7.6.0-8A2BE2)](pubspec.yaml)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**My Squad** is a premier community engagement platform and creator showcase built natively with Flutter. Designed for creators, builders, and active community members, My Squad brings together real-time leaderboards, daily streak tracking, interactive discovery hubs, creator pitches, and exclusive member identity cards in a modern glassmorphic experience.

---

## 🌟 Key Features

### 🚀 Creator Pitch & Marquee
Showcase your projects, apps, and ideas directly on the community home dashboard. The interactive marquee lets creators pitch their work to an active audience, driving engagement and user feedback.

### 🌟 Champion Spotlight
Highlight top community contributors and featured projects in an interactive spotlight experience. Inspect creator metrics, explore project details, and connect directly with community innovators.

### 🔍 Discovery Hub & Dynamic Catalog
Explore a curated catalog of indie games, utility software, community tools, and music tracks. Filter by categories or use instant live search to discover new software directly inside the app.

### 🔥 Daily Streak Engine & Celebrations
Maintain continuous daily log-ins and track your active streak. Milestone achievements trigger custom celebration dialogs, reward animations, and community stat boosts.

### 🏆 Real-Time Leaderboards
Compete for top positions on the community leaderboards. Track member contributions, activity stats, and leaderboard ranks synchronized in real-time across the network.

### 💳 Squad Elite Membership & Digital Pass
Unlock your personalized digital identity pass with custom handles, referral codes, country badges, and member stats. Invite friends with one-tap sharing and grow the community squad.

### ⚡ Zero-Latency Sync & Offline Caching
Engineered for ultimate responsiveness. Powered by Provider state management and Firebase Realtime Database with local disk caching for instant page transitions and full offline support.

### 🌐 Passive Background Network Node
Optionally contribute background network routing to help keep community infrastructure decentralized, free, and self-sustaining for all members.

---

## 📱 Download Release APK

Get the compiled release binary directly from GitHub Releases:

📥 **[Download Latest Release (Squad.Ke.apk)](https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk)**

---

## 🛠️ Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev) (Dart SDK `>=3.0.0`)
- **State Management**: Provider (`SyncProvider`)
- **Realtime Data Sync**: Firebase Realtime Database & Firebase Core
- **Push Notifications & Messaging**: Firebase Messaging & Flutter Local Notifications
- **Local Persistence**: `shared_preferences` & custom JSON disk caching
- **UI Aesthetics**: Dark glassmorphic design system with custom canvas textures (`GlassMosaicOverlay`) and animated glowing components

### Project Structure Overview

```text
lib/
├── config/             # Theme configurations and global app styling
├── providers/          # Application state and sync providers (SyncProvider)
├── services/           # Realtime analytics, notifications, and background pulse engines
├── theme/              # Custom color palettes, typography, and glassmorphic gradients
├── utils/              # URL launchers, mailto helpers, and string formatting
└── widgets/            # Core UI components:
    ├── ad_discovery_card.dart          # Discovery Hub media and project cards
    ├── champion_spotlight_dialog.dart  # Champion creator spotlight modal
    ├── creator_pitch_marquee.dart      # Home screen rolling creator pitch banner
    ├── glass_mosaic_texture.dart       # Glassmorphism shader texture layer
    ├── leaderboard_sheet.dart          # Full interactive community leaderboard
    ├── mysquad_splash.dart             # Splash and onboard transition engine
    ├── share_card.dart                 # Digital identity card & referral card
    └── squad_points_card.dart          # Streak counter & point stats card
```

---

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>=3.22.0`)
- Android Studio / VS Code with Flutter & Dart extensions
- Java Development Kit (JDK 17+)
- Android device or emulator running API 24 (Android 7.0) or higher

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/fortunev16-lab/fuzzy-system.git
   cd fuzzy-system
   ```

2. **Fetch Flutter packages:**
   ```bash
   flutter pub get
   ```

3. **Run on a connected Android device:**
   ```bash
   flutter run
   ```

4. **Build release APK:**
   ```bash
   flutter build apk --release
   ```

---

## ⚖️ Privacy & Community Standards

My Squad is built with user privacy and data security at its core. Network routing and user data are strictly isolated, ensuring full transparency. For more details, consult our privacy resources in `privacy-policy.html`.

---

© 2026 My Squad Network. Built with 💙 for creators and community.
