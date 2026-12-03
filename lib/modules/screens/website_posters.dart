import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/constants/app_constants.dart';
import '../../config/constants/drawer_options_list.dart';
import '../../config/theme/app_theme.dart';
import '../../utils/services/poster_image.dart';
import '../../utils/services/upload.dart';
import '../../utils/widgets/toast.dart';
import '../models/website_poster.dart';
import '../repository/website_posters_repo.dart';
import '../widgets/drawer.dart';
import '../widgets/poster_details_dialog.dart';

/// Posters shown in the carousel at the top of the website's home page.
class WebsitePostersScreen extends StatefulWidget {
  const WebsitePostersScreen({super.key});

  @override
  State<WebsitePostersScreen> createState() => _WebsitePostersScreenState();
}

class _WebsitePostersScreenState extends State<WebsitePostersScreen> {
  final repo = WebsitePostersRepository();
  final DrawerOptionList drawerList = DrawerOptionList();
  final picker = ImagePicker();

  List<WebsitePoster> posters = [];
  bool loading = true;
  bool busy = false; // uploading or saving
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _text(Object e) => e.toString().replaceFirst('Exception: ', '');

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = await repo.list();
      if (mounted) setState(() => posters = list);
    } catch (e) {
      if (mounted) setState(() => error = _text(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// Runs a change, then shows the list as the server has it (also after a failure).
  Future<void> _save(Future<void> Function() change, String done) async {
    if (busy) return;
    setState(() => busy = true);
    String message = done;
    try {
      await change();
    } catch (e) {
      message = _text(e);
    }
    if (!mounted) return;
    setState(() => busy = false);
    createToast(message, context);
    await _load();
  }

  /// Uploads an image as a JPG and returns its address and size in pixels.
  Future<({String url, int width, int height})> _upload(XFile file) async {
    final jpg = await posterToJpg(await file.readAsBytes());
    final url = await UploadDownload.uploadBytes(
      jpg.bytes,
      'poster.jpg',
      'image/jpeg',
    );
    return (url: url, width: jpg.width, height: jpg.height);
  }

  /// The dialog's answers as the backend expects them, with new images uploaded.
  Future<Map<String, dynamic>> _fields(PosterDetails d) async {
    final main = d.mainFile == null ? null : await _upload(d.mainFile!);
    final phone = d.phoneFile == null ? null : await _upload(d.phoneFile!);
    return {
      ...d.fields,
      if (main != null) ...{
        'image': main.url,
        'width': main.width,
        'height': main.height,
      },
      if (phone != null) ...{
        'phone_image': phone.url,
        'phone_width': phone.width,
        'phone_height': phone.height,
      } else if (d.removePhoneImage)
        'phone_image': '',
    };
  }

  Future<void> _add() async {
    final file = await pickPosterImage(picker);
    if (file == null || !mounted) return;
    final details = await showPosterDetails(context, repo, picker);
    if (details == null) return;
    await _save(() async {
      final main = await _upload(file);
      await repo.add({
        'image': main.url,
        'width': main.width,
        'height': main.height,
        ...await _fields(details),
      });
    }, 'Poster added to the website');
  }

  Future<void> _edit(WebsitePoster p) async {
    final details = await showPosterDetails(
      context,
      repo,
      picker,
      poster: p,
    );
    if (details == null) return;
    await _save(
      () async => repo.update(p.id, await _fields(details)),
      'Poster saved',
    );
  }

  Future<void> _delete(WebsitePoster p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${p.title}"?'),
        content: const Text(
          'To hide it for now, switch it off instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(() => repo.delete(p.id), 'Poster deleted');
  }

  void _reorder(int from, int to) {
    if (busy || from == to) return;
    setState(() => posters.insert(to, posters.removeAt(from)));
    _save(
      () => repo.reorder(posters.map((p) => p.id).toList()),
      'Order saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final drawerOptions = drawerList.drawerOptions
        .map((o) => o..isActive = o.name == AppBarTitle.websitePosters)
        .toList();
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: GlossyAppBar(
          title: Text(AppBarTitle.websitePosters),
          actions: [
            IconButton(
              onPressed: busy ? null : _load,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
            ),
          ],
        ),
        drawer: Drawer(child: MyDrawer('Sushil', drawerOptions)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: busy || loading || error != null ? null : _add,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate),
          label: Text(busy ? 'Saving…' : 'Add poster'),
        ),
        body: SafeArea(child: _body()),
      ),
    );
  }

  Widget _body() {
    if (loading && posters.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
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
    if (posters.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No posters yet. Tap "Add poster" to show one at the top of the website.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 96),
      buildDefaultDragHandles: false,
      header: const Padding(
        padding: EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          'The first poster is shown first. Drag the handle on the right to change the order.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ),
      itemCount: posters.length,
      onReorderItem: _reorder,
      itemBuilder: (context, i) => _card(posters[i], i),
    );
  }

  Widget _card(WebsitePoster p, int i) {
    return Card(
      key: ValueKey(p.id),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Opacity(
                opacity: p.active ? 1 : 0.4,
                child: Image.network(
                  p.image,
                  width: 84,
                  height: 105,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    width: 84,
                    height: 105,
                    color: Colors.grey[300],
                    child: const Icon(Icons.broken_image),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    p.active ? p.opens : 'Hidden from customers',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  if (p.phoneImage != null)
                    const Text(
                      'Has a phone image',
                      style: TextStyle(color: AppColors.success, fontSize: 13),
                    ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Switch(
                        value: p.active,
                        onChanged: busy
                            ? null
                            : (v) => _save(
                                () => repo.update(p.id, {'active': v}),
                                v ? 'Poster is showing' : 'Poster is hidden',
                              ),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => _edit(p),
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit',
                      ),
                      IconButton(
                        onPressed: busy ? null : () => _delete(p),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.danger,
                        ),
                        tooltip: 'Delete',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ReorderableDragStartListener(
              index: i,
              enabled: !busy,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.drag_handle, color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
