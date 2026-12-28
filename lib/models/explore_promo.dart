/// View model for one Explore spotlight. It is built from the existing
/// `promotions` map, so the data source and field names stay the same.
class ExplorePromo {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final String link;
  final String category;

  /// Device id of the project owner, when the promo record has one.
  /// Used so the owner can reply on the Builder feedback board.
  final String ownerUid;

  const ExplorePromo({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.link,
    required this.category,
    this.ownerUid = '',
  });

  static const String fallbackImageUrl =
      'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png';

  bool get isPromote => id == 'contact_promote_squad';

  factory ExplorePromo.fromMap(Map<String, dynamic> map) {
    return ExplorePromo(
      id: map['id'] as String? ?? map['title'] as String? ?? '',
      title: map['title'] as String? ?? 'Featured Spotlight',
      description: map['desc'] as String? ?? map['subtitle'] as String? ?? '',
      imageUrl:
          map['image'] as String? ??
          map['imageUrl'] as String? ??
          fallbackImageUrl,
      link: map['link'] as String? ?? '',
      category: (map['category'] as String? ?? 'spotlight').trim(),
      ownerUid:
          (map['ownerUid'] ??
                  map['uid'] ??
                  map['buyerUid'] ??
                  map['creatorUid'] ??
                  map['createdBy'] ??
                  map['deviceId'] ??
                  '')
              .toString()
              .trim(),
    );
  }
}
