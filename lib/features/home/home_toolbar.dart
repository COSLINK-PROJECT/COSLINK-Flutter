import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../community/blocked_users_screen.dart' show communityAvatar;
import '../creators/creator_search_screen.dart';
import '../products/products_screen.dart';

class HomeToolbar extends StatelessWidget {
  const HomeToolbar({super.key, required this.onServices, this.announcement});

  final VoidCallback onServices;
  final String? announcement;

  Future<void> _search(BuildContext context) async {
    final result = await _sheet<_SearchTarget>(context, const _SearchPanel());
    if (!context.mounted || result == null) return;
    if (result.scope == _Scope.services) {
      onServices();
      return;
    }
    final page = result.scope == _Scope.products
        ? const ProductsScreen()
        : CreatorSearchScreen(initialCity: result.city);
    Navigator.of(context).push<void>(
      MediaQuery.disableAnimationsOf(context)
          ? PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (_, _, _) => page,
            )
          : MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final user = context.auth.state.user;
    final name = user?.nickname ?? '游客';
    return Row(
      spacing: CoslinkSpace.md,
      children: [
        Semantics(
          label: '$name的头像',
          image: true,
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: 48,
            child: Center(child: communityAvatar(name, user?.avatar, size: 42)),
          ),
        ),
        Expanded(
          child: Material(
            color: scheme.surface,
            shape: StadiumBorder(side: BorderSide(color: scheme.outline)),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              child: InkWell(
                key: const Key('home-search'),
                customBorder: const StadiumBorder(),
                onTap: () => _search(context),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    spacing: CoslinkSpace.sm,
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      Expanded(
                        child: Text(
                          '搜索创作者、服务、商品',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '站内公告',
          style: IconButton.styleFrom(
            foregroundColor: scheme.onSurface,
            minimumSize: const Size.square(48),
          ),
          icon: const Icon(Icons.notifications_none_rounded, size: 23),
          onPressed: () => _sheet<void>(
            context,
            _AnnouncementPanel(
              transport: context.auth.repository.transport,
              cached: announcement,
            ),
          ),
        ),
      ],
    );
  }
}

Future<T?> _sheet<T>(BuildContext context, Widget panel) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: Duration(milliseconds: 260)),
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            CoslinkSpace.lg,
            0,
            CoslinkSpace.lg,
            CoslinkSpace.xl + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: panel,
        ),
      ),
    );

enum _Scope { creators, services, products }

typedef _SearchTarget = ({_Scope scope, String city});

class _SearchPanel extends StatefulWidget {
  const _SearchPanel();
  @override
  State<_SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<_SearchPanel> {
  final _city = TextEditingController();

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  void _submit() =>
      Navigator.pop(context, (scope: _Scope.creators, city: _city.text.trim()));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: CoslinkSpace.md,
    children: [
      Text(
        '按城市找创作者',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      TextField(
        autofocus: true,
        controller: _city,
        maxLength: 100,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: '输入服务城市，留空查看全部',
          counterText: '',
          suffixIcon: IconButton.filled(
            tooltip: '搜索创作者',
            onPressed: _submit,
            icon: const Icon(Icons.search_rounded, size: 20),
          ),
        ),
      ),
      Wrap(
        spacing: CoslinkSpace.sm,
        runSpacing: CoslinkSpace.sm,
        children: [
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.pop(context, (scope: _Scope.services, city: '')),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('筛选服务'),
          ),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.pop(context, (scope: _Scope.products, city: '')),
            icon: const Icon(Icons.shopping_bag_outlined, size: 18),
            label: const Text('搜索商品'),
          ),
        ],
      ),
    ],
  );
}

class _AnnouncementPanel extends StatefulWidget {
  const _AnnouncementPanel({required this.transport, this.cached});
  final ApiTransport transport;
  final String? cached;
  @override
  State<_AnnouncementPanel> createState() => _AnnouncementPanelState();
}

class _AnnouncementPanelState extends State<_AnnouncementPanel> {
  late Future<String> _request = _load();

  Future<String> _load() async {
    final meta = dataOf(await widget.transport.request('GET', 'meta'));
    return (meta['announcement'] as String?)?.trim() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CoslinkSpace.base,
      children: [
        Row(
          spacing: CoslinkSpace.sm,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '站内公告',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: scheme.onSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.xs),
                  Text(
                    '平台动态与活动通知',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '关闭',
              style: IconButton.styleFrom(
                foregroundColor: scheme.onSurfaceVariant,
                minimumSize: const Size.square(44),
              ),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, size: 21),
            ),
          ],
        ),
        const Divider(height: 1),
        FutureBuilder<String>(
          future: _request,
          builder: (context, snapshot) {
            final text = snapshot.data ?? widget.cached?.trim() ?? '';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CoslinkSpace.sm,
              children: [
                if (text.isNotEmpty)
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.7,
                      color: scheme.onSurface,
                    ),
                  ),
                if (snapshot.connectionState != ConnectionState.done)
                  Text(
                    '正在更新公告…',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  )
                else if (snapshot.hasError) ...[
                  Text(
                    failureMessage(snapshot.error!),
                    style: TextStyle(color: scheme.error, fontSize: 13),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _request = _load()),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('重试'),
                  ),
                ] else if (text.isEmpty)
                  Text(
                    '暂无新公告',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
