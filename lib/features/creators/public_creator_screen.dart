import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../services/rating.dart';
import '../services/service_detail_screen.dart';

/// 公开创作者主页：深绿 Hero、服务卡、关于我与 TA 的服务，对齐 Android `PublicCreatorScreen`。
class PublicCreatorScreen extends StatefulWidget {
  const PublicCreatorScreen({super.key, required this.creatorId});

  final int creatorId;

  @override
  State<PublicCreatorScreen> createState() => _PublicCreatorScreenState();
}

class _PublicCreatorScreenState extends State<PublicCreatorScreen> {
  Creator? _creator;
  List<_PublicServiceItem> _services = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 首帧后再读 AppScope，避免在 initState 内调用 dependOnInheritedWidgetOfExactType。
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    final transport = context.auth.repository.transport;
    try {
      final data = dataOf(
        await transport.request('GET', 'creators/${widget.creatorId}'),
      );
      final creator = Creator.fromJson(data);
      final services = asJsonList(data['services'])
          .map(_PublicServiceItem.fromJson)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _creator = creator;
        _services = services;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.status == 404 ? '该主页不存在或已下线' : failureMessage(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = failureMessage(error);
      });
    }
  }

  void _retry() {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    _fetch();
  }

  void _openService(int serviceId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(serviceId: serviceId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final creator = _creator;
    final children = <Widget>[];

    if (_error != null) {
      children.add(
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _error!,
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _retry, child: const Text('重试')),
            ],
          ),
        ),
      );
    } else if (_loading || creator == null) {
      children.add(const LinearProgressIndicator());
    } else {
      children.add(
        BrandHeroCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已认证  ·  ${creator.role}',
                style: const TextStyle(
                  color: Color(0xFFBFDCCB),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                creator.name,
                style: const TextStyle(
                  color: Color(0xFFF6FBF3),
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '服务城市 · ${creator.city}',
                style: const TextStyle(
                  color: Color(0xFFD7E7DB),
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              if (creator.personalCity.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '所在城市 · ${creator.personalCity}',
                  style: const TextStyle(
                    color: Color(0xFFD7E7DB),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  RatingStars(rating: creator.ratingAverage, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    ratingText(creator.ratingAverage, creator.reviewCount),
                    style: const TextStyle(
                      color: Color(0xFFD7E7DB),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      children.add(const SizedBox(height: 14));
      children.add(
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                creator.title.trim().isNotEmpty ? creator.title : creator.role,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                creator.quote,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
      children.add(const SizedBox(height: 20));
      children.add(
        Text(
          '关于我',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        Text(
          creator.bio.trim().isEmpty ? '这位创作者还没有填写介绍。' : creator.bio,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      );
      if (_services.isNotEmpty) {
        children.add(const SizedBox(height: 20));
        children.add(
          Text(
            'TA 的服务',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
        children.add(const SizedBox(height: 10));
        for (final service in _services) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PublicServiceTile(
                item: service,
                onTap: () => _openService(service.id),
              ),
            ),
          );
        }
      }
    }

    return DetailScaffold(title: '创作者主页', children: children);
  }
}

/// 公开主页返回的已发布服务摘要（`services[]` 条目）。
class _PublicServiceItem {
  const _PublicServiceItem({
    required this.id,
    required this.title,
    required this.priceFen,
    required this.hasCover,
  });

  final int id;
  final String title;
  final int priceFen;
  final bool hasCover;

  factory _PublicServiceItem.fromJson(Map<String, dynamic> json) {
    return _PublicServiceItem(
      id: asInt(json['id']),
      title: asString(json['title']),
      priceFen: asInt(json['price_fen']),
      hasCover: asBool(json['has_cover']),
    );
  }
}

class _PublicServiceTile extends StatelessWidget {
  const _PublicServiceTile({required this.item, required this.onTap});

  final _PublicServiceItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = item.title.trim().isEmpty ? '未命名服务' : item.title;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '¥${yuan(item.priceFen)} 起',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
