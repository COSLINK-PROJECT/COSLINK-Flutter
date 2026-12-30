import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import 'service_owner_repository.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen(this.service, {super.key});
  final OwnedService service;
  @override
  State<GalleryScreen> createState() => _GalleryState();
}

class _GalleryState extends State<GalleryScreen> {
  List<CasePhoto>? photos;
  bool busy = false;
  String? error;
  int get id => widget.service.id;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<void> load() => run((repo) async => photos = await repo.gallery(id));
  Future<void> run(Future<void> Function(ServiceOwnerRepository) action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action(ServiceOwnerRepository(context.auth.repository));
    } catch (e) {
      error = failureMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(CasePhoto photo) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这张案例图？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    await run((repo) async {
      await repo.removePhoto(id, photo.id);
      photos!.remove(photo);
    });
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: '作品案例',
    onRefresh: load,
    children: [
      Text(
        widget.service.title,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(letterSpacing: -0.2),
      ),
      const SizedBox(height: CoslinkSpace.sm),
      Text(
        '审核通过后，这些图片将在服务详情公开。请勿上传证件或私人认证材料。',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
          height: 1.55,
        ),
      ),
      if (busy) const LinearProgressIndicator(),
      if (error != null) ...[
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        TextButton(onPressed: load, child: const Text('重新加载')),
      ],
      if (photos != null) ...[
        const SizedBox(height: 16),
        Text('已上传 ${photos!.length} / 6 张'),
        if (photos!.length < 6)
          PhotoPicker(
            label: '添加案例图',
            enabled: !busy,
            onPicked: (bytes) => run((repo) async {
              final photo = await repo.addPhoto(id, bytes);
              photos!.add(photo);
            }),
          ),
        for (final photo in photos!) ...[
          const SizedBox(height: 12),
          RemoteOrDataImage(
            source: photo.image,
            borderRadius: CoslinkRadius.mediaAll,
            fit: BoxFit.contain,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: busy ? null : () => remove(photo),
              child: const Text('删除案例图'),
            ),
          ),
        ],
      ],
    ],
  );
}
