import 'package:material_ui/material_ui.dart';

import '../../core/models/creator_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';

/// 编辑已通过审核的创作者资料：展示名、城市、服务标题、参考起价与介绍。
/// 创作者类型不可在此修改，新增身份需在创作者中心重新申请。
class CreatorEditScreen extends StatefulWidget {
  const CreatorEditScreen({super.key, required this.profile});

  final Creator profile;

  @override
  State<CreatorEditScreen> createState() => _CreatorEditScreenState();
}

class _CreatorEditScreenState extends State<CreatorEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _title;
  late final TextEditingController _price;
  late final TextEditingController _bio;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(text: profile.name);
    _city = TextEditingController(text: profile.city);
    _title = TextEditingController(text: profile.title);
    _price = TextEditingController(
      text: profile.priceFen == null ? '' : profile.amount,
    );
    _bio = TextEditingController(text: profile.bio);
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _title.dispose();
    _price.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _clearMessage() {
    context.auth.dismissMessage();
  }

  Future<void> _save() async {
    final auth = context.auth;
    if (auth.state.busy) return;
    final priceText = _price.text.trim();
    final priceFen = priceText.isEmpty ? null : priceFenFromInput(priceText);
    if (priceText.isNotEmpty && priceFen == null) return;
    await auth.updateCreatorProfile(
      profileId: widget.profile.id,
      name: _name.text,
      city: _city.text,
      title: _title.text,
      bio: _bio.text,
      priceFen: priceFen,
    );
    if (!mounted) return;
    if (auth.state.error == null && auth.state.notice != null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final state = auth.state;
    final scheme = Theme.of(context).colorScheme;
    final enabled = !state.busy;
    final priceText = _price.text.trim();
    final validPrice =
        priceText.isEmpty || priceFenFromInput(priceText) != null;
    final canSave =
        enabled &&
        validPrice &&
        _name.text.trim().isNotEmpty &&
        _city.text.trim().isNotEmpty &&
        _bio.text.trim().isNotEmpty;

    return DetailScaffold(
      title: '编辑创作者资料',
      children: [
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
              '${widget.profile.role}  ·  已认证',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: CoslinkSpace.sm),
        Text(
          '资料修改后立即在公开主页展示；创作者类型不可修改，新增身份请在创作者中心申请。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            height: 1.55,
          ),
        ),
        const SizedBox(height: CoslinkSpace.base),
        Divider(height: 1, color: scheme.outline),
        const SizedBox(height: CoslinkSpace.base),
        AppTextField(
          label: '展示名',
          controller: _name,
          enabled: enabled,
          maxLength: 100,
          onChanged: (_) {
            _clearMessage();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: '服务城市',
          controller: _city,
          enabled: enabled,
          maxLength: 100,
          onChanged: (_) {
            _clearMessage();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: '服务标题（选填）',
          controller: _title,
          enabled: enabled,
          maxLength: 80,
          onChanged: (_) {
            _clearMessage();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: '参考起价（元，留空面议）',
          controller: _price,
          enabled: enabled,
          maxLength: 12,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (value) {
            final filtered = value.replaceAll(RegExp(r'[^0-9.]'), '');
            if (filtered != value) {
              _price.value = TextEditingValue(
                text: filtered,
                selection: TextSelection.collapsed(offset: filtered.length),
              );
            }
            _clearMessage();
            setState(() {});
          },
        ),
        if (!validPrice) ...[
          const SizedBox(height: 8),
          Text(
            '请输入 0–999999.99 之间的金额，最多两位小数',
            style: TextStyle(color: scheme.error, fontSize: 12, height: 1.4),
          ),
        ],
        const SizedBox(height: 12),
        AppTextField(
          label: '创作者介绍',
          controller: _bio,
          enabled: enabled,
          maxLength: 1000,
          maxLines: 4,
          onChanged: (_) {
            _clearMessage();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        Text(
          '服务项目、套餐与作品案例请在「我的服务」中维护。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.5,
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Text(
            state.error!,
            style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: canSave ? _save : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: const RoundedRectangleBorder(
              borderRadius: CoslinkRadius.controlAll,
            ),
          ),
          child: Text(enabled ? '保存修改' : '正在保存…'),
        ),
      ],
    );
  }
}
