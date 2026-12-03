/// A poster in the carousel at the top of the website's home page.
class WebsitePoster {
  final String id;
  final String image;
  final String? phoneImage; // optional, shown on phones instead of image
  final String title;
  final String linkType; // one of linkLabels' keys
  final String linkValue; // the category, tag or search word it opens
  final bool active;

  WebsitePoster({
    required this.id,
    required this.image,
    this.phoneImage,
    required this.title,
    required this.linkType,
    required this.linkValue,
    required this.active,
  });

  static const linkLabels = {
    'none': 'Nothing (just a picture)',
    'all': 'All footwear',
    'category': 'A category',
    'tag': 'A tag',
    'search': 'A search (brand or article)',
  };

  /// Short text for the list, e.g. "Opens: Child Sandal".
  String get opens {
    if (linkType == 'none') return 'Opens nothing';
    if (linkType == 'all') return 'Opens: All footwear';
    if (linkType == 'search') return 'Opens search: $linkValue';
    return 'Opens: $linkValue';
  }

  factory WebsitePoster.fromJSON(Map json) => WebsitePoster(
    id: json['id'] as String,
    image: json['image'] as String,
    phoneImage: json['phone_image'] as String?,
    title: json['title'] as String,
    linkType: json['link_type'] as String,
    linkValue: (json['link_value'] ?? '') as String,
    active: json['active'] == true,
  );
}
