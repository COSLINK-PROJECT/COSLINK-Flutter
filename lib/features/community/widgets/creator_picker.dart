import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/community_models.dart';
import '../../../core/models/creator_models.dart';
import '../community_repository.dart';

/// 选择保存在弹层内，跨搜索、分页保留；只有点完成才替换编辑器里的关联。
Future<List<CommunityCreatorRef>?> pickCommunityCreators(
  BuildContext context,
  CommunityRepository repository,
  List<CommunityCreatorRef> initial,
) => showModalBottomSheet<List<CommunityCreatorRef>>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .85,
      child: _CreatorPicker(repository: repository, initial: initial),
    ),
  ),
);

class _CreatorPicker extends StatefulWidget {
  const _CreatorPicker({required this.repository, required this.initial});
  final CommunityRepository repository;
  final List<CommunityCreatorRef> initial;

  @override
  State<_CreatorPicker> createState() => _CreatorPickerState();
}

class _CreatorPickerState extends State<_CreatorPicker> {
  late final _selected = {for (final c in widget.initial) c.creatorId: c};
  final _search = TextEditingController();
  final _options = <CommunityCreatorOption>[];
  String _query = '';
  int _generation = 0;
  int _page = 0;
  bool _more = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final generation = ++_generation;
    setState(() {
      if (reset) {
        _options.clear();
        _query = _search.text.trim();
        _page = 0;
      }
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.repository.creators(
        q: _query,
        page: _page + 1,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _page = result.page;
        _options.addAll(result.items);
        _more = result.items.isNotEmpty && _options.length < result.total;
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

  void _toggle(CommunityCreatorOption option) {
    setState(() {
      if (_selected.remove(option.id) != null) return;
      if (_selected.length >= maxPostCreators) return;
      _selected[option.id] = CommunityCreatorRef(
        creatorId: option.id,
        userId: option.userId,
        displayName: option.displayName,
        creatorType: option.creatorType,
        relationType: option.creatorType,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final full = _selected.length >= maxPostCreators;
    return SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              Expanded(
                child: Text(
                  '选择创作者 ${_selected.length}/$maxPostCreators',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(context, _selected.values.toList()),
                child: const Text('完成'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              key: const Key('creator-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(reset: true),
              decoration: InputDecoration(
                hintText: '搜索创作者昵称',
                suffixIcon: IconButton(
                  tooltip: '搜索',
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () => _load(reset: true),
                ),
              ),
            ),
          ),
          if (_selected.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final c in _selected.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InputChip(
                        label: Text(c.displayName),
                        onDeleted: () =>
                            setState(() => _selected.remove(c.creatorId)),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              key: ValueKey(_query),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                for (final option in _options)
                  CheckboxListTile(
                    title: Text(option.displayName),
                    subtitle: Text(
                      [
                        creatorRoleLabel(option.creatorType),
                        if (option.serviceCity.isNotEmpty) option.serviceCity,
                      ].join(' · '),
                    ),
                    value: _selected.containsKey(option.id),
                    onChanged: full && !_selected.containsKey(option.id)
                        ? null
                        : (_) => _toggle(option),
                  ),
                if (_loading)
                  const LinearProgressIndicator()
                else if (_error != null) ...[
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: const Text('重试')),
                ] else if (_options.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('没有找到创作者', textAlign: TextAlign.center),
                  )
                else if (_more)
                  TextButton(onPressed: _load, child: const Text('加载更多')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
