import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/creator_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../bookings/bookings_screen.dart';
import '../bookings/schedule_screen.dart';
import '../services/my_services_screen.dart';
import '../services/service_edit_screen.dart';
import 'creator_edit_screen.dart';
import 'creator_reviews_screen.dart';
import 'public_creator_screen.dart';

/// 创作者中心：入驻记录、驳回重提、申请表单，对齐 Android `CreatorScreen`。
class CreatorScreen extends StatefulWidget {
  const CreatorScreen({super.key});

  @override
  State<CreatorScreen> createState() => _CreatorScreenState();
}

class _CreatorScreenState extends State<CreatorScreen> {
  bool _editing = false;
  int _retryId = 0;
  bool _autoRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureHistory());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoRequested) return;
    final state = context.auth.state;
    if (!state.restoring && !state.busy && state.history == null) {
      // 账号恢复 / 登录完成后补拉一次；放帧后执行，避免 build 期间触发请求。
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensureHistory());
    }
  }

  void _ensureHistory() {
    if (!mounted || _autoRequested) return;
    final auth = context.auth;
    final state = auth.state;
    if (state.history != null) {
      _autoRequested = true;
      return;
    }
    if (state.busy || state.restoring) return;
    _autoRequested = true;
    auth.loadHistory();
  }

  void _openForm(int retryId) {
    context.auth.dismissMessage();
    setState(() {
      _retryId = retryId;
      _editing = true;
    });
  }

  void _closeForm() {
    if (!mounted) return;
    setState(() {
      _editing = false;
      _retryId = 0;
    });
  }

  void _push(WidgetBuilder builder) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: builder));
  }

  Future<void> _openEditProfile(Creator profile) async {
    context.auth.dismissMessage();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreatorEditScreen(profile: profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final state = auth.state;
    final history = state.history;

    if (_editing && history != null) {
      Creator? draft;
      for (final record in history.records) {
        if (record.creator.id == _retryId) {
          draft = record.creator;
          break;
        }
      }
      return _ApplicationForm(
        key: ValueKey<int>(_retryId),
        draft: draft,
        occupied: history.occupied,
        onCancel: _closeForm,
        onDone: _closeForm,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final children = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              '入驻记录',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                height: 1.2,
              ),
            ),
          ),
          TextButton(
            onPressed: state.busy ? null : auth.loadHistory,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
              foregroundColor: scheme.onSurfaceVariant,
            ),
            child: const Text('刷新进度'),
          ),
        ],
      ),
      if (state.busy) ...[
        const SizedBox(height: 8),
        const LinearProgressIndicator(),
      ],
      if (state.error != null) ...[
        const SizedBox(height: 10),
        Text(
          state.error!,
          style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
        ),
      ],
      if (state.notice != null) ...[
        const SizedBox(height: 10),
        Text(
          state.notice!,
          style: TextStyle(color: scheme.primary, fontSize: 13, height: 1.5),
        ),
      ],
    ];

    if (history == null) {
      children.add(const SizedBox(height: 16));
      children.add(
        Text(
          '正在读取创作者身份…',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
        ),
      );
    } else {
      final occupied = history.occupied;
      if (history.profiles.isNotEmpty) {
        children.add(const SizedBox(height: CoslinkSpace.base));
        children.add(Divider(height: 1, color: scheme.outline));
        children.add(
          _CreatorEntryCard(
            title: '我的服务',
            caption: '创建套餐、上传封面、提交审核',
            actionLabel: '管理服务',
            onPressed: () => _push((_) => const MyServicesScreen()),
          ),
        );
        children.add(Divider(height: 1, color: scheme.outline));
        children.add(
          _CreatorEntryCard(
            title: '收到的评价',
            caption: '查看客户评分与反馈，已隐藏评价会标注原因',
            actionLabel: '查看评价',
            onPressed: () => _push((_) => const CreatorReviewsScreen()),
          ),
        );
        children.add(Divider(height: 1, color: scheme.outline));
        children.add(
          _CreatorEntryCard(
            title: '我的档期',
            caption: '设置可预约时间，管理已占用时段',
            actionLabel: '管理档期',
            onPressed: () => _push((_) => const ScheduleScreen()),
          ),
        );
        children.add(Divider(height: 1, color: scheme.outline));
        children.add(
          _CreatorEntryCard(
            title: '接单管理',
            caption: '接受或拒绝预约，开始并完成服务',
            actionLabel: '查看预约',
            onPressed: () =>
                _push((_) => const BookingsScreen(initialRole: 'creator')),
          ),
        );
        children.add(Divider(height: 1, color: scheme.outline));
      }

      if (history.records.isEmpty) {
        children.add(const SizedBox(height: CoslinkSpace.base));
        children.add(
          Text(
            '选择你的创作身份，提交一张作品图。通过审核后，大家就能看到你的公开主页。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        );
      }

      for (final record in history.records) {
        final profile = record.approved
            ? history.profileFor(record.creator.type)
            : null;
        children.add(const SizedBox(height: CoslinkSpace.base));
        children.add(
          _RecordCard(
            record: record,
            profile: profile,
            occupied: occupied,
            busy: state.busy,
            onRetry: () => _openForm(record.creator.id),
            onOpenProfile: (id) =>
                _push((_) => PublicCreatorScreen(creatorId: id)),
            onEditProfile: () {
              if (profile != null) _openEditProfile(profile);
            },
            onNewService: (id) =>
                _push((_) => ServiceEditScreen(creatorProfileId: id)),
          ),
        );
      }

      final hasOpenIdentity = creatorIdentities.keys.any(
        (key) => !occupied.contains(key),
      );
      if (hasOpenIdentity) {
        children.add(const SizedBox(height: CoslinkSpace.xl));
        children.add(
          FilledButton(
            onPressed: state.busy ? null : () => _openForm(0),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: const RoundedRectangleBorder(
                borderRadius: CoslinkRadius.controlAll,
              ),
            ),
            child: const Text('申请创作者身份'),
          ),
        );
      }
    }

    return DetailScaffold(title: '创作者中心', children: children);
  }
}

/// 已认证创作者的三张功能入口卡（我的服务 / 我的档期 / 接单管理）。
class _CreatorEntryCard extends StatelessWidget {
  const _CreatorEntryCard({
    required this.title,
    required this.caption,
    required this.actionLabel,
    required this.onPressed,
  });

  final String title;
  final String caption;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(CoslinkRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.base),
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
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.xs),
                  Text(
                    caption,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CoslinkSpace.md),
            Text(
              actionLabel,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, size: 18, color: scheme.primary),
          ],
        ),
      ),
    );
  }
}

/// 单条入驻申请记录卡：状态、摘要、驳回原因 / 重提、已通过的主页入口。
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.profile,
    required this.occupied,
    required this.busy,
    required this.onRetry,
    required this.onOpenProfile,
    required this.onEditProfile,
    required this.onNewService,
  });

  final ApplicationRecord record;
  final Creator? profile;
  final Set<String> occupied;
  final bool busy;
  final VoidCallback onRetry;
  final ValueChanged<int> onOpenProfile;
  final VoidCallback onEditProfile;
  final ValueChanged<int> onNewService;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final creator = record.creator;
    final rejected = record.rejected;
    final title = creator.title.trim().isNotEmpty
        ? creator.title
        : creator.role;
    final approvedProfile = record.approved ? profile : null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.base),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  creator.role,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                record.statusLabel,
                style: TextStyle(
                  color: rejected ? scheme.error : scheme.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: CoslinkSpace.sm),
          Text(
            '${creator.name} · ${creator.city} · ${record.date}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$title  ·  ${creator.quote}',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
          if (rejected) ...[
            const SizedBox(height: 10),
            Text(
              '驳回原因：${record.reason}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (!occupied.contains(creator.type)) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: busy ? null : onRetry,
                  child: const Text('修改并重新提交'),
                ),
              ),
            ],
          ] else if (approvedProfile != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => onOpenProfile(approvedProfile.id),
                  child: const Text('查看公开主页'),
                ),
                OutlinedButton(
                  onPressed: onEditProfile,
                  child: const Text('编辑资料'),
                ),
                OutlinedButton(
                  onPressed: () => onNewService(approvedProfile.id),
                  child: const Text('发布服务'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 创作者入驻 / 驳回重提表单：同页切换，返回回列表，对齐 Android `ApplicationForm`。
class _ApplicationForm extends StatefulWidget {
  const _ApplicationForm({
    super.key,
    required this.draft,
    required this.occupied,
    required this.onCancel,
    required this.onDone,
  });

  final Creator? draft;
  final Set<String> occupied;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  @override
  State<_ApplicationForm> createState() => _ApplicationFormState();
}

class _ApplicationFormState extends State<_ApplicationForm> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _bio = TextEditingController();

  String _type = '';
  Uint8List? _image;
  bool _initialized = false;
  bool _userPrefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.auth.state.user;
    if (!_initialized) {
      _initialized = true;
      final draft = widget.draft;
      _type = draft?.type ?? '';
      _name.text = draft != null ? draft.name : (user?.nickname ?? '');
      _city.text = draft != null ? draft.city : (user?.city ?? '');
      _title.text = draft?.title ?? '';
      _price.text = draft?.priceFen == null ? '' : draft!.amount;
      _bio.text = draft?.bio ?? '';
      _userPrefilled = user != null;
      return;
    }
    // 用户资料异步加载完成后再补填一次新申请的默认展示名 / 城市。
    if (!_userPrefilled && user != null) {
      _userPrefilled = true;
      if (widget.draft == null) {
        if (_name.text.isEmpty) _name.text = user.nickname;
        if (_city.text.isEmpty) _city.text = user.city;
      }
    }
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

  void _cancel() {
    if (context.auth.state.busy) return;
    context.auth.dismissMessage();
    widget.onCancel();
  }

  Future<void> _submit() async {
    final auth = context.auth;
    final image = _image;
    if (auth.state.busy || image == null) return;
    final fen = priceFenFromInput(_price.text);
    final fields = <String, String>{
      'creator_type': _type,
      'display_name': _name.text.trim(),
      'service_city': _city.text.trim(),
      'service_title': _title.text.trim(),
      'introduction': _bio.text.trim(),
    };
    if (fen != null) fields['price_fen'] = fen.toString();
    await auth.applyCreator(fields, image);
    if (!mounted) return;
    final state = context.auth.state;
    if (state.error == null && state.notice != null) {
      widget.onDone();
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.auth.state;
    final enabled = !state.busy;
    final priceText = _price.text;
    final fen = priceFenFromInput(priceText);
    final validPrice = priceText.isEmpty || fen != null;
    final identityReady =
        creatorIdentities.containsKey(_type) &&
        !widget.occupied.contains(_type);
    final canSubmit =
        enabled &&
        identityReady &&
        validPrice &&
        _image != null &&
        _name.text.trim().isNotEmpty &&
        _city.text.trim().isNotEmpty &&
        _title.text.trim().isNotEmpty &&
        _bio.text.trim().isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !mounted) return;
        _cancel();
      },
      child: DetailScaffold(
        title: '创作者入驻',
        children: [
          Text(
            '创作身份',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in creatorIdentities.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _type == entry.key,
                  onSelected: enabled && !widget.occupied.contains(entry.key)
                      ? (_) => setState(() => _type = entry.key)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: '展示名',
            controller: _name,
            enabled: enabled,
            maxLength: 100,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: '服务城市',
            controller: _city,
            enabled: enabled,
            maxLength: 100,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: '服务标题',
            controller: _title,
            enabled: enabled,
            maxLength: 80,
            onChanged: (_) => setState(() {}),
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
            maxLines: 3,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Text(
            '以上内容通过审核后公开。作品图仅供审核，不会展示在主页。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          PhotoPicker(
            label: '选择作品图',
            enabled: enabled,
            onPicked: (bytes) => setState(() => _image = bytes),
          ),
          if (_image != null) ...[
            const SizedBox(height: 12),
            PhotoPreview(_image!, height: 132),
          ],
          if (state.error != null) ...[
            const SizedBox(height: 12),
            Text(
              state.error!,
              style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canSubmit ? _submit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: const RoundedRectangleBorder(
                borderRadius: CoslinkRadius.controlAll,
              ),
            ),
            child: Text(enabled ? '提交审核' : '正在提交…'),
          ),
        ],
      ),
    );
  }
}
