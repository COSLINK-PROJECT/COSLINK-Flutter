import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'product_detail_screen.dart';
import 'product_edit_screen.dart';
import 'product_repository.dart';
import 'product_status_badge.dart';
import 'product_widgets.dart';

/// 我的商品：全部状态（草稿/待审核/已发布/已驳回/已下架），按状态提供查看、编辑、提交、下架与删除。
/// 状态变更不做乐观更新：操作后重新拉取 GET /products/mine，失败展示服务端文案后再刷新。
class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key});

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends ProductState<MyProductsScreen> {
  List<OwnedProduct>? _items;
  String? _listError;
  String? _actionError;
  String? _notice;
  bool _busy = false;

  @override
  void identityChanged() {
    _items = null;
    _listError = null;
    _actionError = null;
    _notice = null;
    _busy = false;
    if (signedIn && !restoring) _loadMine();
  }

  Future<void> _loadMine() async {
    if (!mounted || !signedIn || restoring) return;
    final token = ++generation;
    setState(() => _listError = null);
    try {
      final items = await repo.mine();
      if (current(token)) setState(() => _items = items);
    } catch (error) {
      if (current(token)) setState(() => _listError = failureMessage(error));
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _loadMine();
  }

  Future<void> _act(
    String success,
    Future<void> Function(ProductRepository currentRepo) action,
  ) async {
    if (_busy) return;
    final currentRepo = repo;
    final token = ++generation;
    setState(() {
      _busy = true;
      _actionError = null;
      _notice = null;
    });
    try {
      await action(currentRepo);
      if (!current(token)) return;
      setState(() => _notice = success);
    } catch (error) {
      if (!current(token)) return;
      setState(() => _actionError = failureMessage(error));
    }
    await _loadMine();
    if (mounted && currentRepo == repo) {
      setState(() => _busy = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: destructive
                  ? TextButton.styleFrom(foregroundColor: scheme.error)
                  : null,
              child: Text(action),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  Future<void> _openCreate() async {
    if (_busy) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProductEditScreen()));
    if (mounted) await _loadMine();
  }

  Future<void> _openEdit(OwnedProduct item) async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductEditScreen(product: item)),
    );
    if (mounted) await _loadMine();
  }

  Future<void> _openDetail(OwnedProduct item) async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(productId: item.id),
      ),
    );
    if (mounted) await _loadMine();
  }

  Future<void> _submit(OwnedProduct item) {
    return _act(
      item.status == 'rejected' ? '已重新提交审核，请等待管理员审核' : '已提交审核，请等待管理员审核',
      (currentRepo) => currentRepo.submit(item.id),
    );
  }

  Future<void> _offline(OwnedProduct item) async {
    if (_busy) return;
    final ok = await _confirm(
      title: '下架这件商品？',
      message: '下架后商品会从商品市场隐藏，你可以重新提交审核后再上架。',
      action: '确认下架',
    );
    if (!ok || !mounted) return;
    await _act('商品已下架', (currentRepo) => currentRepo.offline(item.id));
  }

  Future<void> _delete(OwnedProduct item) async {
    if (_busy) return;
    final ok = await _confirm(
      title: '删除这件商品？',
      message: '删除后商品与收藏记录将一并移除，且无法恢复。',
      action: '确认删除',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _act('商品已删除', (currentRepo) => currentRepo.delete(item.id));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DetailScaffold(
      title: '我的商品',
      onRefresh: _refresh,
      children: protectedBody('登录后即可管理你发布的商品。', () {
        final items = _items;
        return [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'MY LISTINGS',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: CoslinkSpace.sm),
          Text(
            '管理你的闲置与创作好物',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: CoslinkSpace.sm),
          Text(
            '草稿、待审核、已发布、已驳回与已下架的商品都在这里；审核状态以服务端为准。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: CoslinkSpace.base),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _busy ? null : _openCreate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('发布新商品'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                shape: const RoundedRectangleBorder(
                  borderRadius: CoslinkRadius.controlAll,
                ),
              ),
            ),
          ),
          const SizedBox(height: CoslinkSpace.lg),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          if (_actionError != null) ...[
            Text(
              _actionError!,
              style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
          ],
          if (items == null && _listError != null)
            ErrorStateCard(
              title: '暂时无法加载我的商品',
              message: _listError!,
              onRetry: _loadMine,
            )
          else if (items == null)
            const SkeletonList(count: 2)
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '共 ${items.length} 件商品',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : _refresh,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                  child: const Text('刷新'),
                ),
              ],
            ),
            if (_listError != null) ...[
              Text(
                '刷新失败：$_listError',
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (items.isEmpty) ...[
              const EmptyStateCard(
                icon: Icons.inventory_2_outlined,
                title: '还没有发布商品',
                message: '发布你的第一件商品，审核通过后会出现在商品市场。',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _openCreate,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const RoundedRectangleBorder(
                    borderRadius: CoslinkRadius.controlAll,
                  ),
                ),
                child: const Text('发布新商品'),
              ),
            ] else
              for (var index = 0; index < items.length; index++) ...[
                if (index > 0)
                  Divider(height: 1, thickness: 1, color: scheme.outline),
                _OwnedProductCard(
                  item: items[index],
                  busy: _busy,
                  onView: () => _openEdit(items[index]),
                  onEdit: () => _openEdit(items[index]),
                  onDetail: () => _openDetail(items[index]),
                  onSubmit: () => _submit(items[index]),
                  onOffline: () => _offline(items[index]),
                  onDelete: () => _delete(items[index]),
                ),
              ],
          ],
          const SizedBox(height: 8),
        ];
      }),
    );
  }
}

class _OwnedProductCard extends StatelessWidget {
  const _OwnedProductCard({
    required this.item,
    required this.busy,
    required this.onView,
    required this.onEdit,
    required this.onDetail,
    required this.onSubmit,
    required this.onOffline,
    required this.onDelete,
  });

  final OwnedProduct item;
  final bool busy;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDetail;
  final VoidCallback onSubmit;
  final VoidCallback onOffline;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = item.status == 'pending';
    final published = item.status == 'published';
    final submittable = item.submittable;
    final reason = item.reviewReason.trim();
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
              const SizedBox(width: 8),
              ProductStatusBadge(status: item.status),
            ],
          ),
          const SizedBox(height: CoslinkSpace.xs + 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatPrice(item.priceFen),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${item.categoryName}  ·  ${productTradeTypeLabel(item.tradeType)}  ·  ${item.city}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item.imageCount} 张图片  ·  收藏 ${item.favoriteCount}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: CoslinkSpace.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.error.withAlpha(20),
                borderRadius: BorderRadius.circular(CoslinkRadius.small),
              ),
              child: Text(
                '审核/处理说明：$reason',
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 12.5,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: CoslinkSpace.md),
          if (item.cover != null)
            RemoteOrDataImage(
              source: item.cover,
              height: 150,
              borderRadius: CoslinkRadius.mediaAll,
            )
          else
            Container(
              width: double.infinity,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withAlpha(120),
                borderRadius: CoslinkRadius.mediaAll,
              ),
              child: Text(
                '暂无图片',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                ),
              ),
            ),
          const SizedBox(height: CoslinkSpace.md),
          if (pending) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : onView,
                  child: const Text('查看'),
                ),
                FilledButton.tonal(onPressed: null, child: const Text('编辑')),
                FilledButton(onPressed: null, child: const Text('提交审核')),
                TextButton(onPressed: null, child: const Text('删除')),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '审核中，暂不可修改、删除或提交审核；审核结束后可重新操作。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (published)
                  OutlinedButton(
                    onPressed: busy ? null : onDetail,
                    child: const Text('查看详情'),
                  ),
                if (published || submittable)
                  FilledButton.tonal(
                    onPressed: busy ? null : onEdit,
                    child: const Text('编辑'),
                  ),
                if (submittable)
                  FilledButton(
                    onPressed: busy ? null : onSubmit,
                    child: Text(item.status == 'rejected' ? '重新提交审核' : '提交审核'),
                  ),
                if (published)
                  OutlinedButton(
                    onPressed: busy ? null : onOffline,
                    child: const Text('下架'),
                  ),
                TextButton(
                  onPressed: busy ? null : onDelete,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: const Text('删除'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
