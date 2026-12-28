import 'package:share_plus/share_plus.dart';
import '../providers/sync_provider.dart';

/// Shares the My Squad invite message with the member's referral code.
Future<void> shareSquadApp(SyncProvider provider) async {
  final String message =
      "Join me on My Squad. Use my code: ${provider.referralCode}.\n\nDownload: https://github.com/fortunev16-lab/fuzzy-system/releases/download/main/Squad.Ke.apk";
  await Share.share(message);
}
