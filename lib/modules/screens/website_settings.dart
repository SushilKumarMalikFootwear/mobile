import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../config/constants/app_constants.dart';
import '../../config/constants/drawer_options_list.dart';
import '../../config/theme/app_theme.dart';
import '../../utils/services/upload.dart';
import '../../utils/widgets/toast.dart';
import '../models/website_settings.dart';
import '../repository/website_settings_repo.dart';
import '../widgets/category_photo_picker.dart';
import '../widgets/drawer.dart';
import '../widgets/podium_preview.dart';

/// Website settings: category photos, and the podiums (SVGs) and podium colours
/// that website photos use.
/// Every change is saved straight away.
class WebsiteSettingsScreen extends StatefulWidget {
  const WebsiteSettingsScreen({super.key});

  @override
  State<WebsiteSettingsScreen> createState() => _WebsiteSettingsScreenState();
}

class _WebsiteSettingsScreenState extends State<WebsiteSettingsScreen> {
  final repo = WebsiteSettingsRepository();
  final DrawerOptionList drawerList = DrawerOptionList();

  WebsiteSettings? settings;
  List<String> categories = [];
  bool busy = false; // uploading or saving
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _text(Object e) => e.toString().replaceFirst('Exception: ', '');
  static String _newId() => 'new${DateTime.now().microsecondsSinceEpoch}';
  static String _height(double v) => '${v > 0 ? '+' : ''}${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final (s, c) = await (repo.get(fresh: true), repo.categories()).wait;
      if (mounted) {
        setState(() {
          settings = s;
          categories = c;
        });
      }
    } on ParallelWaitError catch (_) {
      if (mounted) setState(() => error = "Can't reach the server. Try again.");
    } catch (e) {
      if (mounted) setState(() => error = _text(e));
    }
  }

  /// Saves a changed copy of the settings; the screen keeps the old ones if it fails.
  Future<void> _change(void Function(WebsiteSettings s) change, String done) async {
    if (busy || settings == null) return;
    final copy = WebsiteSettings.fromJSON(settings!.toJSON())
      ..defaultPodiumId = settings!.defaultPodiumId
      ..defaultColorId = settings!.defaultColorId;
    change(copy);
    setState(() => busy = true);
    String message = done;
    try {
      final saved = await repo.save(copy);
      if (mounted) setState(() => settings = saved);
    } catch (e) {
      message = _text(e);
    }
    if (!mounted) return;
    setState(() => busy = false);
    createToast(message, context);
  }

  // ---------- Category photos ----------

  Future<void> _chooseCategoryPhoto(String category) async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CategoryPhotoPicker(category: category)),
    );
    if (id == null) return;
    await _change((s) {
      _dropCategoryPhoto(s, category);
      s.categoryPhotos.add(CategoryPhoto(category: category, footwearId: id));
    }, 'Photo saved for $category');
  }

  void _dropCategoryPhoto(WebsiteSettings s, String category) =>
      s.categoryPhotos.removeWhere((c) => c.category.toLowerCase() == category.toLowerCase());

  Widget _categoryTile(WebsiteSettings s, String category) {
    final chosen = s.categoryPhoto(category);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CatalogPhoto(image: chosen?.photo?['image'] as String?, podium: chosen?.photo?['podium'], size: 64),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  chosen == null
                      ? 'Automatic'
                      : chosen.photo?['name']?.toString() ??
                            'The chosen product is hidden or sold out, so the website picks a photo.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          if (chosen != null)
            IconButton(
              onPressed: busy ? null : () => _change((x) => _dropCategoryPhoto(x, category), '$category is automatic again'),
              icon: const Icon(Icons.close),
              tooltip: 'Back to automatic',
            ),
          TextButton(
            onPressed: busy ? null : () => _chooseCategoryPhoto(category),
            child: Text(chosen == null ? 'Choose' : 'Change'),
          ),
        ],
      ),
    );
  }

  // ---------- Podiums ----------

  Future<void> _addPodium() async {
    if (busy) return;
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['svg']);
    if (file == null || !mounted) return;
    setState(() => busy = true);
    String? url;
    try {
      url = await UploadDownload.uploadBytes(await file.readAsBytes(), file.name, 'image/svg+xml');
    } catch (e) {
      if (mounted) createToast(_text(e), context);
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (url == null) return;
    final name = file.name.replaceFirst(RegExp(r'\.svg$', caseSensitive: false), '');
    final p = Podium(id: _newId(), name: name, url: url, defaultOffset: 3);
    final edited = await _podiumDialog(p, isNew: true);
    if (edited == null) return; // the unused upload is harmless
    await _change((s) => s.podiums.add(edited), 'Podium added');
  }

  Future<void> _editPodium(Podium p) async {
    final edited = await _podiumDialog(Podium.fromJSON(p.toJSON()));
    if (edited == null) return;
    await _change((s) {
      final i = s.podiums.indexWhere((x) => x.id == p.id);
      if (i >= 0) s.podiums[i] = edited;
    }, 'Podium saved');
  }

  Future<void> _deletePodium(Podium p) async {
    final ok = await _confirm(
      'Delete podium "${p.name}"?',
      'Photos that use it will show the default podium instead.',
    );
    if (!ok) return;
    await _change((s) => s.podiums.removeWhere((x) => x.id == p.id), 'Podium deleted');
  }

  /// Name and default shoe height of a podium, with a preview.
  Future<Podium?> _podiumDialog(Podium p, {bool isNew = false}) {
    final nameCtrl = TextEditingController(text: p.name);
    double offset = p.defaultOffset;
    return showDialog<Podium>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          void move(double by) => setLocal(() => offset = (offset + by).clamp(-40, 40).toDouble());
          return AlertDialog(
            title: Text(isNew ? 'New podium' : 'Edit podium'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Cylinder'),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: PodiumPreview(
                      podium: p,
                      color: settings?.defaultColor?.color,
                      offset: offset,
                      shoe: Image.asset('assets/podium_sample_shoe.png'),
                      size: 220,
                    ),
                  ),
                  const SizedBox(height: 8),
                  HeightControl(value: offset, onMove: move, label: 'Shoe height'),
                  const Text(
                    'Where the shoe stands on this podium. A photo can still be moved on its own.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    createToast('Give the podium a name.', ctx);
                    return;
                  }
                  Navigator.pop(ctx, p..name = name..defaultOffset = offset);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ---------- Colours ----------

  Future<void> _addColour() async {
    final c = await _colourDialog(PodiumColor(id: _newId(), name: '', hex: '#f5efe6'), isNew: true);
    if (c == null) return;
    await _change((s) => s.colors.add(c), 'Colour added');
  }

  Future<void> _editColour(PodiumColor c) async {
    final edited = await _colourDialog(PodiumColor.fromJSON(c.toJSON()));
    if (edited == null) return;
    await _change((s) {
      final i = s.colors.indexWhere((x) => x.id == c.id);
      if (i >= 0) s.colors[i] = edited;
    }, 'Colour saved');
  }

  Future<void> _deleteColour(PodiumColor c) async {
    final ok = await _confirm(
      'Delete colour "${c.name}"?',
      'Photos that use it will show the default colour instead.',
    );
    if (!ok) return;
    await _change((s) => s.colors.removeWhere((x) => x.id == c.id), 'Colour deleted');
  }

  Future<void> _addUsualColours() => _change((s) {
    for (final (name, hex) in WebsiteSettings.presets) {
      s.colors.add(PodiumColor(id: _newId() + name, name: name, hex: hex));
    }
    s.defaultColorId ??= s.colors.first.id;
  }, 'Colours added');

  Future<PodiumColor?> _colourDialog(PodiumColor c, {bool isNew = false}) {
    final nameCtrl = TextEditingController(text: c.name);
    final hexCtrl = TextEditingController(text: c.hex);
    return showDialog<PodiumColor>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final colour = hexToColor(hexCtrl.text);
          final podium = settings?.defaultPodium;
          return AlertDialog(
            title: Text(isNew ? 'New colour' : 'Edit colour'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Cream'),
                  ),
                  TextField(
                    controller: hexCtrl,
                    onChanged: (_) => setLocal(() {}),
                    decoration: InputDecoration(
                      labelText: 'Colour code',
                      hintText: '#f5efe6',
                      errorText: colour == null ? 'A code like #f5efe6' : null,
                      suffixIcon: Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircleAvatar(radius: 10, backgroundColor: colour ?? Colors.transparent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (name, hex) in WebsiteSettings.presets)
                        ActionChip(
                          avatar: CircleAvatar(backgroundColor: hexToColor(hex)),
                          label: Text(name),
                          onPressed: () => setLocal(() {
                            hexCtrl.text = hex;
                            if (nameCtrl.text.trim().isEmpty) nameCtrl.text = name;
                          }),
                        ),
                    ],
                  ),
                  if (podium != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: PodiumPreview(
                        podium: podium,
                        color: colour,
                        offset: podium.defaultOffset,
                        shoe: Image.asset('assets/podium_sample_shoe.png'),
                        size: 180,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final hex = hexCtrl.text.trim().toLowerCase();
                  if (name.isEmpty || hexToColor(hex) == null) {
                    createToast(name.isEmpty ? 'Give the colour a name.' : 'Enter a colour code like #f5efe6.', ctx);
                    return;
                  }
                  Navigator.pop(ctx, c..name = name..hex = hex.startsWith('#') ? hex : '#$hex');
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<bool> _confirm(String title, String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    return ok == true;
  }

  // ---------- Screen ----------

  @override
  Widget build(BuildContext context) {
    final drawerOptions = drawerList.drawerOptions
        .map((o) => o..isActive = o.name == AppBarTitle.websiteSettings)
        .toList();
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: GlossyAppBar(
          title: Text(AppBarTitle.websiteSettings),
          actions: [
            if (busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
          ],
        ),
        drawer: Drawer(child: MyDrawer('Sushil', drawerOptions)),
        body: SafeArea(child: _body()),
      ),
    );
  }

  Widget _body() {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    final s = settings;
    if (s == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 40),
      children: [
        _section(
          icon: Icons.category_outlined,
          title: 'Category photos',
          help: 'Choose which product\'s photo stands for each category on the home page. '
              'Automatic uses the first product in stock.',
          children: [for (final c in categories) _categoryTile(s, c)],
        ),
        _section(
          icon: Icons.view_in_ar_outlined,
          title: 'Podiums',
          help: 'The stand under the shoes in website photos. Upload an SVG drawn on a square, '
              'with the podium at the bottom, in white and light greys (the colour is added on top).',
          children: [
            if (s.podiums.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No podiums yet: the website shows its built-in cream cylinder.'),
              ),
            for (final p in s.podiums) _podiumTile(s, p),
            if (s.podiums.length > 1) ...[
              const SizedBox(height: 8),
              _defaultPicker<String>(
                label: 'Default podium',
                value: s.defaultPodium?.id,
                items: [for (final p in s.podiums) (p.id, p.name)],
                onChanged: (id) => _change((x) => x.defaultPodiumId = id, 'Default podium saved'),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: busy ? null : _addPodium,
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload podium SVG'),
            ),
          ],
        ),
        _section(
          icon: Icons.palette_outlined,
          title: 'Podium colours',
          help: 'Choose one for each website photo. White parts of the podium take the colour; its shading stays.',
          children: [
            if (s.colors.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No colours yet: podiums show their own colours.'),
              ),
              TextButton.icon(
                onPressed: busy ? null : _addUsualColours,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Add the usual 5 (Cream, Greige, Light grey, Charcoal, Matte black)'),
              ),
            ],
            for (final c in s.colors)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: c.color,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
                  ),
                ),
                title: Text(c.name),
                subtitle: Text(c.hex + (c.id == s.defaultColorId ? ' · default' : '')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(onPressed: busy ? null : () => _editColour(c), icon: const Icon(Icons.edit), tooltip: 'Edit'),
                    IconButton(
                      onPressed: busy ? null : () => _deleteColour(c),
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Delete',
                    ),
                  ],
                ),
              ),
            if (s.colors.isNotEmpty) ...[
              const SizedBox(height: 8),
              _defaultPicker<String>(
                label: 'Default colour',
                value: s.defaultColor?.id ?? '',
                items: [('', 'None (podium\'s own colours)'), for (final c in s.colors) (c.id, c.name)],
                onChanged: (id) => _change(
                  (x) => x.defaultColorId = (id == null || id.isEmpty) ? null : id,
                  'Default colour saved',
                ),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: busy ? null : _addColour,
              icon: const Icon(Icons.add),
              label: const Text('Add colour'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _podiumTile(WebsiteSettings s, Podium p) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: PodiumPreview(
            podium: p,
            color: s.defaultColor?.color,
            offset: p.defaultOffset,
            shoe: Image.asset('assets/podium_sample_shoe.png'),
            size: 84,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                'Shoe height ${_height(p.defaultOffset)}${p.id == s.defaultPodium?.id ? ' · default' : ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        IconButton(onPressed: busy ? null : () => _editPodium(p), icon: const Icon(Icons.edit), tooltip: 'Edit'),
        IconButton(
          onPressed: busy ? null : () => _deletePodium(p),
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete',
        ),
      ],
    ),
  );

  Widget _defaultPicker<T>({
    required String label,
    required T? value,
    required List<(T, String)> items,
    required ValueChanged<T?> onChanged,
  }) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [for (final (v, text) in items) DropdownMenuItem(value: v, child: Text(text))],
    onChanged: busy ? null : onChanged,
  );

  Widget _section({
    required IconData icon,
    required String title,
    required String help,
    required List<Widget> children,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.text),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.text)),
          ],
        ),
        const SizedBox(height: 4),
        Text(help, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
}
