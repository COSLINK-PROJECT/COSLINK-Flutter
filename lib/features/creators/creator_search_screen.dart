import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/repositories/creator_repository.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'public_creator_screen.dart';

/// 创作者搜索：按创作身份与服务城市筛选，进入公开主页。
class CreatorSearchScreen extends StatefulWidget {
  const CreatorSearchScreen({super.key});

  @override
  State<CreatorSearchScreen> createState() => _CreatorSearchScreenState();
}

class _CreatorSearchScreenState extends State<CreatorSearchScreen> {
  final TextEditingController _city = TextEditingController();

  List<Creator> _items = const [];
  int _total = 0;
  int _page = 1;
  String _type = '';
  String _cityQuery = '';
  bool _loading = true;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final repo = CreatorRepository(context.auth.repository);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.search(
        type: _type,
        city: _cityQuery,
        page: _page,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = page.items;
        _total = page.total;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loading = false;
      });
    }
  }

  void _selectType(String type) {
    if (_type == type && _page == 1) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _type = type;
      _page = 1;
    });
    _load();
  }

  void _search() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _cityQuery = _city.text.trim();
      _page = 1;
    });
    _load();
  }

  void _reset() {
    _city.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _type = '';
      _cityQuery = '';
      _page = 1;
    });
    _load();
  }

  void _goPage(int page) {
    if (page < 1 || page == _page) return;
    setState(() => _page = page);
    _load();
  }

  void _openCreator(int id) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PublicCreatorScreen(creatorId: id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showPager = _page > 1 || _total > 20;
    return DetailScaffold(
      title: '找创作者',
      onRefresh: _load,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '创作身份',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('全部'),
                    selected: _type.isEmpty,
                    onSelected: (_) => _selectType(''),
                  ),
                  for (final entry in creatorIdentities.entries)
                    FilterChip(
                      label: Text(entry.value),
                      selected: _type == entry.key,
                      onSelected: (_) => _selectType(entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: '服务城市',
                controller: _city,
                maxLength: 100,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _loading ? null : _search,
                      child: const Text('搜索'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _loading ? null : _reset,
                    child: const Text('重置'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          ErrorStateCard(message: _error!, onRetry: _load)
        else if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else ...[
          Text(
            '${_cityQuery.isEmpty ? '全部城市' : _cityQuery}  ·  共 $_total 位创作者',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          if (_items.isEmpty)
            const EmptyStateCard(
              icon: Icons.people_outline_rounded,
              title: '暂时没有匹配的创作者',
              message: '换一个创作身份或城市再试试。',
            )
          else
            for (final creator in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CreatorCard(
                  creator: creator,
                  onTap: () => _openCreator(creator.id),
                ),
              ),
          if (showPager) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _page > 1 ? () => _goPage(_page - 1) : null,
                  child: const Text('上一页'),
                ),
                Text(
                  '第 $_page 页',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton(
                  onPressed: _page * 20 < _total
                      ? () => _goPage(_page + 1)
                      : null,
                  child: const Text('下一页'),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

class _CreatorCard extends StatelessWidget {
  const _CreatorCard({required this.creator, required this.onTap});

  final Creator creator;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    creator.name,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  creator.quote,
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${creator.role}  ·  ${creator.city}',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (creator.title.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                creator.title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ],
            if (creator.bio.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                creator.bio,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
