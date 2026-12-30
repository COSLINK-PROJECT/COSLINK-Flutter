import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import '../messages/chat_screen.dart';
import '../messages/message_repository.dart';
import 'my_products_screen.dart';
import 'product_widgets.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final int productId;
  @override
  State<ProductDetailScreen> createState() => _DetailState();
}

class _DetailState extends ProductState<ProductDetailScreen> {
  ProductDetail? _item;
  FavoriteResult? _favorite;
  String? _error, _actionError;
  bool _busy = false, _prompt = false;
  int _index = 0;
  @override
  void identityChanged() {
    _busy = _prompt = false;
    _item = null;
    if (!restoring) _load();
  }

  Future<void> _load() async {
    if (restoring || _busy) return;
    final token = ++generation;
    setState(() {
      _item = null;
      _error = _actionError = null;
      _favorite = null;
      _index = 0;
    });
    try {
      final item = await repo.detail(widget.productId);
      if (current(token)) setState(() => _item = item);
    } catch (e) {
      if (current(token)) setState(() => _error = failureMessage(e));
    }
  }

  Future<void> _act(ProductDetail item, {required bool contact}) async {
    if (_busy) return;
    if (!signedIn) {
      setState(() => _prompt = true);
      return;
    }
    final token = generation;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      if (contact) {
        final conversation = await MessageRepository(context.auth.repository)
            .create(item.seller.id);
        if (!mounted || token != generation) return;
        if (conversation.id <= 0) throw const ApiException('暂时无法打开会话');
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChatScreen(
              conversationId: conversation.id,
              initialDraft: '你好，我对商品「${item.title}」感兴趣。',
            ),
          ),
        );
      } else {
        final result = await repo.setFavorite(
          item.id,
          !(_favorite?.favorited ?? item.favoritedByMe),
        );
        if (current(token)) setState(() => _favorite = result);
      }
    } catch (e) {
      if (current(token)) setState(() => _actionError = failureMessage(e));
    } finally {
      if (current(token)) setState(() => _busy = false);
    }
  }

  Future<void> _manage() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MyProductsScreen()));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return DetailScaffold(
      title: '商品详情',
      onRefresh: _load,
      children: [
        if (_error != null)
          ErrorStateCard(title: '暂时无法查看商品', message: _error!, onRetry: _load)
        else if (item == null)
          const SkeletonList(count: 1)
        else
          ..._content(item),
      ],
    );
  }

  List<Widget> _content(ProductDetail item) {
    final scheme = Theme.of(context).colorScheme;
    final seller = item.seller, avatar = decodeAvatar(seller.avatar);
    final liked = _favorite?.favorited ?? item.favoritedByMe;
    final count = _favorite?.favoriteCount ?? item.favoriteCount;
    return [
      if (item.images.isEmpty)
        ProductCover(item.cover, height: 200)
      else
        ClipRRect(
          borderRadius: CoslinkRadius.mediaAll,
          child: SizedBox(
            height: 255,
            child: Stack(
              children: [
                PageView.builder(
                  itemCount: item.images.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: RemoteOrDataImage(
                      source: item.images[i].image,
                      height: 255,
                      borderRadius: BorderRadius.zero,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: PillTag(
                    label: '${_index + 1} / ${item.images.length}',
                    background: Colors.black54,
                    foreground: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: CoslinkSpace.base),
      Text(
        item.summary,
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: 1.4,
        ),
      ),
      const SizedBox(height: CoslinkSpace.sm),
      Text(
        item.title,
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          height: 1.22,
          letterSpacing: -0.4,
        ),
      ),
      const SizedBox(height: CoslinkSpace.sm),
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            formatPrice(item.priceFen),
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(width: CoslinkSpace.sm),
          Expanded(
            child: Text(
              '发布于 ${formatDateTime(item.createdAt)}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: CoslinkSpace.base),
      if (item.isMine) ...[
        Text(
          '这是你发布的商品',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
      ],
      Wrap(
        spacing: 12,
        children: [
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _act(item, contact: false),
            icon: Icon(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            ),
            label: Text(liked ? '已收藏 $count' : '收藏 $count'),
          ),
          if (item.isMine)
            FilledButton(onPressed: _manage, child: const Text('我的商品'))
          else
            FilledButton(
              onPressed: _busy ? null : () => _act(item, contact: true),
              child: const Text('联系卖家'),
            ),
        ],
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_actionError != null) ...[
        const SizedBox(height: 8),
        Text(_actionError!, style: TextStyle(color: scheme.error)),
      ],
      if (_prompt && !signedIn) ...[
        const SizedBox(height: 10),
        const Text('登录后即可收藏商品并联系卖家。'),
        const SizedBox(height: 10),
        const AuthForm(),
      ],
      const SizedBox(height: CoslinkSpace.lg),
      Divider(height: 1, color: scheme.outline),
      const SizedBox(height: CoslinkSpace.base),
      Row(
        children: [
          if (avatar == null)
            AuthorAvatar(name: seller.displayName, size: 40)
          else
            PhotoPreview(
              avatar,
              width: 40,
              height: 40,
              borderRadius: BorderRadius.circular(20),
            ),
          const SizedBox(width: CoslinkSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '卖家 · ${seller.displayName}',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (seller.city.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '常驻 ${seller.city}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      if (seller.bio.isNotEmpty) ...[
        const SizedBox(height: CoslinkSpace.sm),
        Text(
          seller.bio,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.55,
          ),
        ),
      ],
      const SizedBox(height: CoslinkSpace.lg),
      Divider(height: 1, color: scheme.outline),
      const SizedBox(height: CoslinkSpace.base),
      Text(
        '商品描述',
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      const SizedBox(height: CoslinkSpace.sm),
      Text(
        item.description,
        style: TextStyle(color: scheme.onSurface, fontSize: 14, height: 1.65),
      ),
      const SizedBox(height: CoslinkSpace.base),
    ];
  }
}
