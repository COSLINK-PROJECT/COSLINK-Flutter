import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import 'market_repository.dart';
import 'service_detail_screen.dart';

class FavoriteButton extends StatefulWidget {
  const FavoriteButton(this.id, {super.key});
  final int id;
  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool? saved;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) sync();
    });
  }

  Future<void> sync() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = MarketRepository(context.auth.repository);
      saved = await repo.favorite(
        widget.id,
        setTo: saved == null ? null : !saved!,
      );
    } catch (e) {
      error = failureMessage(e);
      saved = null;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      OutlinedButton.icon(
        onPressed: busy ? null : sync,
        icon: Icon(saved == true ? Icons.favorite : Icons.favorite_border),
        label: Text(
          error != null
              ? '重试读取收藏'
              : saved == null
              ? '读取收藏中…'
              : saved!
              ? '取消收藏'
              : '收藏服务',
        ),
      ),
      if (error != null) Text(error!),
    ],
  );
}

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesState();
}

class _FavoritesState extends State<FavoritesScreen> {
  int page = 1;
  ServicePage? result;
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<void> load([int? target]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = MarketRepository(context.auth.repository);
      var next = target ?? page;
      var data = await repo.favorites(next);
      if (next > 1 && data.items.isEmpty) {
        next = 1;
        data = await repo.favorites(1);
      }
      result = data;
      page = next;
    } catch (e) {
      error = failureMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: '收藏的服务',
    onRefresh: load,
    children: [
      if (busy)
        const LinearProgressIndicator()
      else if (error != null) ...[
        Text(error!),
        TextButton(onPressed: load, child: const Text('重试')),
      ] else if (result != null) ...[
        if (result!.items.isEmpty) const Text('暂无可查看的收藏。下架的服务会暂时隐藏。'),
        for (var index = 0; index < result!.items.length; index++) ...[
          if (index > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: Theme.of(context).colorScheme.outline,
            ),
          _FavoriteTile(
            item: result!.items[index],
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ServiceDetailScreen(serviceId: result!.items[index].id),
                ),
              );
              if (mounted) await load();
            },
          ),
        ],
        if (result!.total > 20)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: page > 1 ? () => load(page - 1) : null,
                child: const Text('上一页'),
              ),
              Text('第 $page 页'),
              TextButton(
                onPressed: page * 20 < result!.total
                    ? () => load(page + 1)
                    : null,
                child: const Text('下一页'),
              ),
            ],
          ),
      ],
    ],
  );
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.item, required this.onTap});

  final ServiceCardItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CoslinkRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.base),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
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
                  const SizedBox(height: CoslinkSpace.xs + 2),
                  Text(
                    '${item.displayName} · ${item.city}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CoslinkSpace.md),
            Text(
              item.quote,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
