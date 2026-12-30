import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/models/product_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'product_repository.dart';

/// 仅在恢复结束或账号切换时重新读取，忽略主题、登录表单忙碌等通知。
abstract class ProductState<T extends StatefulWidget> extends State<T> {
  late ProductRepository repo;
  int generation = 0;
  (bool, bool, int?)? _identity;
  bool get signedIn => _identity?.$2 == true;
  bool get restoring => _identity?.$1 == true;
  bool current(int token) => mounted && token == generation;
  void identityChanged();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth, state = auth.state;
    final identity = (state.restoring, state.signedIn, state.user?.id);
    if (_identity == identity) return;
    _identity = identity;
    repo = ProductRepository(auth.repository);
    generation++;
    identityChanged();
  }

  List<Widget> protectedBody(String prompt, List<Widget> Function() content) {
    if (restoring) {
      return const [
        SizedBox(height: 8),
        LinearProgressIndicator(),
        SizedBox(height: 10),
        Text('正在恢复登录状态…'),
      ];
    }
    if (!signedIn) {
      return [Text(prompt), const SizedBox(height: 14), const AuthForm()];
    }
    return content();
  }
}

class ProductCover extends StatelessWidget {
  const ProductCover(this.source, {super.key, this.height = 110});
  final String? source;
  final double height;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (source != null) {
      return RemoteOrDataImage(
        source: source,
        height: height,
        borderRadius: CoslinkRadius.mediaAll,
      );
    }
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: CoslinkRadius.mediaAll,
      ),
      child: Icon(
        Icons.image_outlined,
        semanticLabel: '暂无商品图片',
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

class ProductPanel extends StatelessWidget {
  const ProductPanel({super.key, required this.children, this.onTap});
  final List<Widget> children;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: CoslinkRadius.cardAll,
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}

List<Widget> productResults(
  BuildContext context,
  ProductPage? result,
  String? error,
  Future<void> Function(int) load,
  ValueChanged<int> open, {
  required bool favorites,
}) {
  if (error != null) {
    return [
      ErrorStateCard(
        title: '暂时无法加载商品',
        message: error,
        onRetry: () => load(result?.page ?? 1),
      ),
    ];
  }
  if (result == null) return const [SkeletonList()];
  final scheme = Theme.of(context).colorScheme;
  final page = result.page;
  return [
    Text(
      '共 ${result.total} 件商品  ·  第 $page 页',
      style: TextStyle(
        color: scheme.onSurfaceVariant,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
    ),
    const SizedBox(height: CoslinkSpace.sm),
    if (result.items.isEmpty)
      EmptyStateCard(
        icon: favorites
            ? Icons.favorite_border_rounded
            : Icons.search_off_rounded,
        title: favorites ? '还没有收藏商品' : '暂时没有匹配的商品',
        message: favorites ? '在商品详情点击「收藏」，仍在售的商品会显示在这里。' : '换个分类、关键词或价格区间再试试。',
      ),
    for (var index = 0; index < result.items.length; index++) ...[
      if (index > 0) Divider(height: 1, thickness: 1, color: scheme.outline),
      _ProductRow(
        item: result.items[index],
        onTap: () => open(result.items[index].id),
      ),
    ],
    if (page > 1 || result.total > 20)
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: page > 1 ? () => load(page - 1) : null,
            child: const Text('上一页'),
          ),
          Text(
            '第 $page 页',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextButton(
            onPressed: page * 20 < result.total ? () => load(page + 1) : null,
            child: const Text('下一页'),
          ),
        ],
      ),
  ];
}

/// 商品列表行：封面在左、文字在右，整行可点；条目间用全宽细线分隔，不再套卡片。
class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.item, required this.onTap});

  final ProductCard item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CoslinkRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 92, child: ProductCover(item.cover, height: 92)),
            const SizedBox(width: CoslinkSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            height: 1.32,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: CoslinkSpace.sm),
                      Text(
                        formatPrice(item.priceFen),
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoslinkSpace.xs + 2),
                  Text(
                    item.summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.sm + 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.seller.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Icon(
                        item.favoritedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 14,
                        color: item.favoritedByMe
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        ' ${item.favoriteCount}',
                        semanticsLabel: '收藏 ${item.favoriteCount}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
