import 'package:share_plus/share_plus.dart';
import '../providers/sync_provider.dart';

/// Shares the My Squad invite message with the member's referral code.
Future<void> shareSquadApp(SyncProvider provider) async {
  final String message =
      "Yo! 👊 I'm part of the My Squad community. Join me, use my code: ${provider.referralCode} and let's build together! 🚀\n\nDownload here: https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk";
  await Share.share(message);
}
