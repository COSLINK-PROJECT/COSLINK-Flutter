import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import 'gallery_screen.dart';
import 'service_detail_screen.dart';
import 'service_edit_screen.dart';
import 'service_owner_repository.dart';

class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({super.key});

  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  List<OwnedService>? _items;
  String? _error;
  String? _notice;
  bool _busy = false;
  int _generation = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      final auth = context.auth;
      if (auth.state.history == null) {
        auth.loadHistory();
      }
      _loadMine();
    });
  }

  Future<void> _loadMine() async {
    final generation = ++_generation;
    final repo = ServiceOwnerRepository(context.auth.repository);
    setState(() => _error = null);
    try {
      final items = await repo.mine();
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = items;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _loadMine();
  }

  Future<void> _act(
    String success,
    Future<void> Function(ServiceOwnerRepository repo) action,
  ) async {
    if (_busy) return;
    final repo = ServiceOwnerRepository(context.auth.repository);
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action(repo);
      if (!mounted) return;
      setState(() => _notice = success);
      await _loadMine();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = failureMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _openEditor({
    int serviceId = 0,
    int creatorProfileId = 0,
  }) async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceEditScreen(
          serviceId: serviceId,
          creatorProfileId: creatorProfileId,
        ),
      ),
    );
    if (!mounted) return;
    await _loadMine();
  }

  Future<void> _openDetail(int serviceId) async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(serviceId: serviceId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final history = context.auth.state.history;
    final profiles = history?.profiles ?? const <Creator>[];
    final items = _items;
    return DetailScaffold(
      title: '我的服务',
      onRefresh: _refresh,
      children: [
        if (_busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[
          Text(
            _error!,
            style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 10),
        ],
        if (_notice != null) ...[
          Text(
            _notice!,
            style: TextStyle(
              color: scheme.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (history == null)
          Text(
            '正在读取创作者身份…',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          )
        else if (profiles.isEmpty)
          Text(
            '通过创作者审核后即可发布服务。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final profile in profiles)
                FilledButton.tonal(
                  onPressed: _busy
                      ? null
                      : () => _openEditor(creatorProfileId: profile.id),
                  child: Text('以「${profile.role} · ${profile.name}」发布服务'),
                ),
            ],
          ),
        const SizedBox(height: 18),
        if (items == null && _error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          )
        else if (items == null)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: _busy ? null : () => _loadMine(),
              child: const Text('重试'),
            ),
          )
        else if (items.isEmpty)
          Text(
            '还没有服务。选择创作者身份后即可创建第一个服务。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          )
        else
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              Divider(height: 1, thickness: 1, color: scheme.outline),
            _OwnedServiceCard(
              item: items[index],
              busy: _busy,
              onEdit: () => _openEditor(serviceId: items[index].id),
              onDetail: () => _openDetail(items[index].id),
              onSubmit: () => _act('已提交审核，请等待管理员审核', (repo) async {
                await repo.submit(items[index].id);
              }),
              onOffline: () => _act('服务已下架', (repo) async {
                await repo.offline(items[index].id);
              }),
              onCover: (jpeg) => _act('封面已更新', (repo) async {
                await repo.uploadCover(items[index].id, jpeg);
              }),
              onRemoveCover: () => _act('封面已删除', (repo) async {
                await repo.deleteCover(items[index].id);
              }),
            ),
          ],
      ],
    );
  }
}

class _OwnedServiceCard extends StatelessWidget {
  const _OwnedServiceCard({
    required this.item,
    required this.busy,
    required this.onEdit,
    required this.onDetail,
    required this.onSubmit,
    required this.onOffline,
    required this.onCover,
    required this.onRemoveCover,
  });

  final OwnedService item;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDetail;
  final VoidCallback onSubmit;
  final VoidCallback onOffline;
  final ValueChanged<Uint8List> onCover;
  final VoidCallback onRemoveCover;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = item.cover?.trim();
    final hasCover = cover != null && cover.isNotEmpty;
    final summary = StringBuffer(
      '${item.packages.length} 个套餐  ·  ${item.quote}',
    );
    if (item.activeBookings > 0) {
      summary.write('  ·  ${item.activeBookings} 个进行中预约');
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    height: 1.32,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                item.statusLabel,
                style: TextStyle(
                  color: item.status == 'rejected'
                      ? scheme.error
                      : scheme.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: CoslinkSpace.xs + 2),
          Text(
            '${item.categoryName}  ·  ${serviceModeLabel(item.serviceMode)}  ·  ${item.city}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            summary.toString(),
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          if (item.reviewReason.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '驳回原因：${item.reviewReason}',
              style: TextStyle(
                color: scheme.error,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
          if (hasCover) ...[
            const SizedBox(height: CoslinkSpace.md),
            RemoteOrDataImage(
              source: item.cover,
              height: 150,
              borderRadius: CoslinkRadius.mediaAll,
            ),
          ],
          const SizedBox(height: CoslinkSpace.md),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.editable)
                FilledButton.tonal(
                  onPressed: busy ? null : onEdit,
                  child: const Text('编辑'),
                ),
              if (item.coverEditable)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GalleryScreen(item),
                          ),
                        ),
                  child: const Text('管理案例图'),
                ),
              if (item.submittable)
                FilledButton(
                  onPressed: busy ? null : onSubmit,
                  child: Text(item.status == 'rejected' ? '重新提交审核' : '提交审核'),
                ),
              if (item.status == 'published') ...[
                OutlinedButton(
                  onPressed: busy ? null : onDetail,
                  child: const Text('查看详情'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : onOffline,
                  child: const Text('下架'),
                ),
              ],
              if (item.coverEditable && hasCover)
                TextButton(
                  onPressed: busy ? null : onRemoveCover,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: const Text('删除封面'),
                ),
            ],
          ),
          if (item.coverEditable) ...[
            const SizedBox(height: 10),
            PhotoPicker(
              label: hasCover ? '更换封面' : '上传封面',
              enabled: !busy,
              onPicked: onCover,
            ),
          ],
        ],
      ),
    );
  }
}
