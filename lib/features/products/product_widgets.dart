import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/models/product_models.dart';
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
      return RemoteOrDataImage(source: source, height: height);
    }
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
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
        borderRadius: BorderRadius.circular(22),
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
      style: TextStyle(color: scheme.onSurfaceVariant),
    ),
    const SizedBox(height: 10),
    if (result.items.isEmpty)
      EmptyStateCard(
        icon: favorites
            ? Icons.favorite_border_rounded
            : Icons.search_off_rounded,
        title: favorites ? '还没有收藏商品' : '暂时没有匹配的商品',
        message: favorites ? '在商品详情点击「收藏」，仍在售的商品会显示在这里。' : '换个分类、关键词或价格区间再试试。',
      ),
    for (final item in result.items)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ProductPanel(
          onTap: () => open(item.id),
          children: [
            Row(
              children: [
                SizedBox(width: 96, child: ProductCover(item.cover)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        formatPrice(item.priceFen),
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        item.summary,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.seller.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(
                            item.favoritedByMe
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 16,
                            color: item.favoritedByMe
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                          Text(
                            ' ${item.favoriteCount}',
                            semanticsLabel: '收藏 ${item.favoriteCount}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    if (page > 1 || result.total > 20)
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: page > 1 ? () => load(page - 1) : null,
            child: const Text('上一页'),
          ),
          Text('第 $page 页'),
          TextButton(
            onPressed: page * 20 < result.total ? () => load(page + 1) : null,
            child: const Text('下一页'),
          ),
        ],
      ),
  ];
}
