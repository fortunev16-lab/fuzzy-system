import 'package:firebase_database/firebase_database.dart';

import 'explore_engagement_service.dart';
import 'live_write.dart';
import 'pulse_analytics_service.dart';

/// Sends an Explore listing request to the private `pending_promotions` queue.
///
/// Admins review each request in the web admin panel. Approval creates the
/// public listing.
class PromotionRequestService {
  PromotionRequestService._();

  static final PromotionRequestService instance = PromotionRequestService._();

  static const int maxTitle = 60;
  static const int maxDesc = 200;
  static const int maxLink = 400;
  static const int maxImage = 500;
  static const int maxContact = 80;

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  static bool _isWebUrl(String value) {
    final Uri? uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  Future<void> submit({
    required String title,
    required String category,
    required String desc,
    required String link,
    String image = '',
    String contact = '',
  }) async {
    final String cleanTitle = title.trim();
    final String cleanCategory = category.trim().toLowerCase();
    final String cleanDesc = desc.trim();
    final String cleanLink = link.trim();
    final String cleanImage = image.trim();
    final String cleanContact = contact.trim();

    if (cleanTitle.length < 3 || cleanTitle.length > maxTitle) {
      throw ArgumentError('Keep the title between 3 and $maxTitle characters.');
    }
    if (!RegExp(r'^[a-z0-9][a-z0-9 _-]{1,23}$').hasMatch(cleanCategory)) {
      throw ArgumentError('Pick a category for this listing.');
    }
    if (cleanDesc.length < 5 || cleanDesc.length > maxDesc) {
      throw ArgumentError(
        'Keep the description between 5 and $maxDesc characters.',
      );
    }
    if (cleanLink.length > maxLink || !_isWebUrl(cleanLink)) {
      throw ArgumentError('Add a full link that starts with https://');
    }
    if (cleanImage.isNotEmpty &&
        (cleanImage.length > maxImage || !_isWebUrl(cleanImage))) {
      throw ArgumentError('Image link must start with https://');
    }
    if (cleanContact.length > maxContact) {
      throw ArgumentError('Keep contact details under $maxContact characters.');
    }

    final DatabaseReference reqRef = _db.child('pending_promotions').push();
    await liveWrite<void>((LiveWriteGuard guard) async {
      final String uid = (await PulseAnalyticsService().getDeviceId()).trim();
      if (uid.isEmpty) {
        throw StateError('Could not link this device. Try again.');
      }
      final String rawHandle = await ExploreEngagementService.instance
          .currentHandle(uid);
      final String handle = rawHandle.trim().isEmpty
          ? 'Squad Member'
          : rawHandle.trim().substring(
              0,
              rawHandle.trim().length > 64 ? 64 : rawHandle.trim().length,
            );
      String country = 'XX';
      try {
        final DataSnapshot countrySnap = await _db
            .child('leaderboard')
            .child(uid)
            .child('country')
            .get();
        final String raw = countrySnap.value?.toString().trim() ?? '';
        if (raw.isNotEmpty) {
          final String upper = raw.toUpperCase();
          country = upper.length > 8 ? upper.substring(0, 8) : upper;
        }
      } catch (_) {}
      guard.ensureActive();
      await reqRef.set(<String, dynamic>{
        'uid': uid,
        'handle': handle,
        'country': country,
        'title': cleanTitle,
        'category': cleanCategory,
        'desc': cleanDesc,
        'link': cleanLink,
        'image': cleanImage,
        'contact': cleanContact,
        'status': 'pending',
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
    }, revert: () => reqRef.remove());
  }
}
