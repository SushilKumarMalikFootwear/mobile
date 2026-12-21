import 'package:flutter/material.dart';

/// A podium for website photos: an SVG drawn on a square the size of the photo.
class Podium {
  String id; // a temporary "new…" id until the settings are saved
  String name;
  String url;
  double defaultOffset; // shoe height, % of the photo (+ is lower)

  Podium({required this.id, required this.name, required this.url, this.defaultOffset = 0});

  factory Podium.fromJSON(Map m) => Podium(
    id: m['id'].toString(),
    name: (m['name'] ?? '').toString(),
    url: (m['url'] ?? '').toString(),
    defaultOffset: (m['default_offset'] as num?)?.toDouble() ?? 0,
  );

  Map<String, dynamic> toJSON() => {'id': id, 'name': name, 'url': url, 'default_offset': defaultOffset};
}

/// A colour a podium can be tinted with.
class PodiumColor {
  String id;
  String name;
  String hex; // #rrggbb

  PodiumColor({required this.id, required this.name, required this.hex});

  factory PodiumColor.fromJSON(Map m) =>
      PodiumColor(id: m['id'].toString(), name: (m['name'] ?? '').toString(), hex: (m['hex'] ?? '#ffffff').toString());

  Map<String, dynamic> toJSON() => {'id': id, 'name': name, 'hex': hex};

  Color get color => hexToColor(hex) ?? Colors.white;
}

/// "#f5efe6" → Color, or null if it isn't a colour code.
Color? hexToColor(String hex) {
  final h = hex.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return null;
  return Color(0xFF000000 | int.parse(h, radix: 16));
}

/// The product whose photo stands for a category on the website's home page.
class CategoryPhoto {
  final String category;
  final String footwearId;
  final Map? photo; // {name, image, podium} as shown now; null = hidden or sold out

  CategoryPhoto({required this.category, required this.footwearId, this.photo});

  factory CategoryPhoto.fromJSON(Map m) => CategoryPhoto(
    category: (m['category'] ?? '').toString(),
    footwearId: (m['footwear_id'] ?? '').toString(),
    photo: m['photo'] is Map ? m['photo'] : null,
  );

  Map<String, dynamic> toJSON() => {'category': category, 'footwear_id': footwearId, 'photo': photo};
}

class WebsiteSettings {
  List<Podium> podiums;
  List<PodiumColor> colors;
  String? defaultPodiumId;
  String? defaultColorId;
  List<CategoryPhoto> categoryPhotos;

  WebsiteSettings({
    required this.podiums,
    required this.colors,
    this.defaultPodiumId,
    this.defaultColorId,
    List<CategoryPhoto>? categoryPhotos,
  }) : categoryPhotos = categoryPhotos ?? [];

  factory WebsiteSettings.fromJSON(Map m) => WebsiteSettings(
    podiums: (m['podiums'] as List? ?? []).whereType<Map>().map(Podium.fromJSON).toList(),
    colors: (m['podium_colors'] as List? ?? []).whereType<Map>().map(PodiumColor.fromJSON).toList(),
    defaultPodiumId: m['default_podium_id']?.toString(),
    defaultColorId: m['default_color_id']?.toString(),
    categoryPhotos: (m['category_photos'] as List? ?? []).whereType<Map>().map(CategoryPhoto.fromJSON).toList(),
  );

  Map<String, dynamic> toJSON() => {
    'podiums': podiums.map((p) => p.toJSON()).toList(),
    'podium_colors': colors.map((c) => c.toJSON()).toList(),
    'default_podium_id': defaultPodiumId,
    'default_color_id': defaultColorId,
    'category_photos': categoryPhotos.map((c) => c.toJSON()).toList(),
  };

  /// The owner's choice for a category, or null (the website picks a photo).
  CategoryPhoto? categoryPhoto(String category) =>
      categoryPhotos.where((c) => c.category.toLowerCase() == category.toLowerCase()).firstOrNull;

  Podium? podium(String? id) => podiums.where((p) => p.id == id).firstOrNull;
  PodiumColor? color(String? id) => colors.where((c) => c.id == id).firstOrNull;
  Podium? get defaultPodium => podium(defaultPodiumId) ?? podiums.firstOrNull;
  PodiumColor? get defaultColor => color(defaultColorId);

  /// What the website draws for a photo's choice (same rules as the backend).
  ({Podium? podium, Color? color, double offset}) resolve(String? podiumId, String? colorId, double? offset) {
    final p = podium(podiumId) ?? defaultPodium;
    final c = colorId == originalColors ? null : (color(colorId) ?? defaultColor);
    return (podium: p, color: c?.color, offset: offset ?? p?.defaultOffset ?? 0);
  }

  /// color_id meaning "the SVG's own colours".
  static const originalColors = 'original';

  /// The usual colours, offered when none are set up yet.
  static final presets = [
    ('Cream', '#f5efe6'),
    ('Greige', '#e5e0d8'),
    ('Light grey', '#e6eaee'),
    ('Charcoal', '#636970'),
    ('Matte black', '#36383b'),
  ];
}
