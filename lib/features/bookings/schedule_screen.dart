import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';
import '../services/service_owner_repository.dart';
import 'booking_models.dart';
import 'schedule_repository.dart';

const _invalidRangeMessage = '请输入有效日期（yyyy-MM-dd）、时间（HH:mm）和 15–1440 分钟时长';
const _pastStartMessage = '开始时间不能早于当前时间';

/// 我的档期：发布 / 查看 / 删除可预约时间，并可选择关联到某个已发布服务。
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _timeController = TextEditingController(
    text: '10:00',
  );
  final TextEditingController _durationController = TextEditingController(
    text: '60',
  );
  final TextEditingController _remarkController = TextEditingController();

  List<OwnedSchedule>? _items;
  List<OwnedService> _services = const <OwnedService>[];
  String? _error;
  String? _notice;
  bool _busy = false;
  bool _showForm = false;

  String _date = '';
  String _time = '10:00';
  String _duration = '60';
  String _remark = '';
  int _serviceId = 0;

  int _generation = 0;
  bool _authObserved = false;
  bool _lastSignedIn = false;
  bool _lastRestoring = true;
  bool _historyRequested = false;
  bool _historyPending = false;

  @override
  void initState() {
    super.initState();
    _date = _defaultDate();
    _dateController.text = _date;
  }

  @override
  void dispose() {
    _generation++;
    _dateController.dispose();
    _timeController.dispose();
    _durationController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  static String _defaultDate() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return '${tomorrow.year.toString().padLeft(4, '0')}-'
        '${twoDigits(tomorrow.month)}-${twoDigits(tomorrow.day)}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    final state = auth.state;
    final signedIn = state.signedIn;
    final restoring = state.restoring;

    // 首次进入已登录页面时，如尚未加载创作者历史则补充加载；
    // 延迟到帧结束后执行，避免在 build 阶段同步触发 AuthController 通知。
    if (!signedIn) {
      _historyRequested = false;
      _historyPending = false;
    } else if (!restoring &&
        state.history == null &&
        !state.busy &&
        !_historyRequested &&
        !_historyPending) {
      _historyPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _historyPending = false;
        if (!mounted) return;
        final current = context.auth;
        final latest = current.state;
        if (!latest.signedIn ||
            latest.restoring ||
            latest.busy ||
            latest.history != null) {
          return;
        }
        _historyRequested = true;
        unawaited(current.loadHistory());
      });
    }

    if (_authObserved &&
        signedIn == _lastSignedIn &&
        restoring == _lastRestoring) {
      return;
    }
    _authObserved = true;
    _lastSignedIn = signedIn;
    _lastRestoring = restoring;
    if (signedIn && !restoring) {
      unawaited(_load(fromDependency: true));
    } else if (!signedIn && !restoring) {
      _generation++;
      _items = null;
      _services = const <OwnedService>[];
      _error = null;
      _notice = null;
      _busy = false;
    }
  }

  Future<void> _load({bool fromDependency = false}) async {
    if (!mounted) return;
    final auth = context.auth;
    if (!auth.state.signedIn || auth.state.restoring) return;
    final generation = ++_generation;
    if (fromDependency) {
      _error = null;
    } else {
      setState(() => _error = null);
    }

    try {
      final loaded = await ScheduleRepository(auth.repository).mine();
      if (!mounted || generation != _generation) return;
      setState(() => _items = loaded);
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = failureMessage(error));
    }

    try {
      final loadedServices = await ServiceOwnerRepository(auth.repository)
          .mine();
      if (!mounted || generation != _generation) return;
      setState(() => _services = loadedServices);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _services = const <OwnedService>[]);
    }
  }

  ({String start, String end})? _range() {
    return scheduleIsoRange(_date, _time, int.tryParse(_duration.trim()) ?? 0);
  }

  bool _startsInFuture(String startIso) {
    final start = parseInstant(startIso);
    if (start == null) return false;
    return start.isAfter(DateTime.now().subtract(const Duration(seconds: 60)));
  }

  void _onDurationChanged(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final clipped = digits.length > 4 ? digits.substring(0, 4) : digits;
    if (clipped != value) {
      _durationController.value = TextEditingValue(
        text: clipped,
        selection: TextSelection.collapsed(offset: clipped.length),
      );
    }
    setState(() => _duration = clipped);
  }

  Future<void> _submit() async {
    final valid = _range();
    if (valid == null || _busy || !_startsInFuture(valid.start)) return;
    final auth = context.auth;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await ScheduleRepository(auth.repository).create(
        startAt: valid.start,
        endAt: valid.end,
        remark: _remark,
        serviceId: _serviceId > 0 ? _serviceId : null,
      );
      if (!mounted) return;
      _remarkController.clear();
      setState(() {
        _notice = '档期已发布';
        _remark = '';
        _showForm = false;
      });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = failureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _remove(OwnedSchedule slot) async {
    if (_busy || slot.booked) return;
    final auth = context.auth;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await ScheduleRepository(auth.repository).delete(slot.id);
      if (!mounted) return;
      setState(() => _notice = '档期已删除');
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = failureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmDelete(OwnedSchedule slot) async {
    if (_busy || slot.booked) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('删除这个档期？'),
          content: Text(
            '${formatTimeRange(slot.startAt, slot.endAt)} 将从可预约时间中移除。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;
    await _remove(slot);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.auth.state;
    final children = <Widget>[];

    if (state.restoring) {
      children.addAll(<Widget>[
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(
          '正在恢复登录状态…',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
      ]);
    } else if (!state.signedIn) {
      children.addAll(<Widget>[
        Text(
          '登录后即可发布档期并管理可预约时间。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
        const SizedBox(height: 14),
        const AuthForm(),
      ]);
    } else {
      children.addAll(_buildSignedIn(context, scheme));
    }

    return PopScope(
      canPop: !_busy,
      child: DetailScaffold(title: '我的档期', children: children),
    );
  }

  List<Widget> _buildSignedIn(BuildContext context, ColorScheme scheme) {
    final textTheme = Theme.of(context).textTheme;
    final range = _range();
    final startsInFuture = range != null && _startsInFuture(range.start);
    final formError = range == null
        ? _invalidRangeMessage
        : (startsInFuture ? null : _pastStartMessage);
    final canSubmit = !_busy && formError == null;
    final items = _items;
    final children = <Widget>[];

    children.add(
      Container(
        padding: const EdgeInsets.fromLTRB(
          CoslinkSpace.lg,
          CoslinkSpace.base,
          CoslinkSpace.lg,
          CoslinkSpace.lg,
        ),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: CoslinkRadius.cardAll,
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 26,
              height: 3,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: CoslinkSpace.md),
            Text(
              '让客户挑选可预约时间',
              style: textTheme.headlineSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              '档期默认对所有已发布服务开放，也可只绑定一个服务。已产生预约的档期不能删除。',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );

    if (_busy) {
      children.add(const SizedBox(height: 12));
      children.add(const LinearProgressIndicator());
    }
    if (_error != null) {
      children.add(const SizedBox(height: 12));
      children.add(
        Text(_error!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
    }
    if (_notice != null) {
      children.add(const SizedBox(height: 10));
      children.add(
        Text(
          _notice!,
          style: TextStyle(
            color: scheme.primary,
            fontWeight: FontWeight.w600,
            height: 1.5,
          ),
        ),
      );
    }

    children.add(const SizedBox(height: CoslinkSpace.base));
    children.add(
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '已发布档期',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          FilledButton.tonal(
            onPressed: _busy
                ? null
                : () => setState(() => _showForm = !_showForm),
            child: Text(_showForm ? '收起' : '新建档期'),
          ),
        ],
      ),
    );

    if (_showForm) {
      children.add(const SizedBox(height: 12));
      children.add(
        _buildForm(
          scheme,
          textTheme,
          range,
          startsInFuture,
          formError,
          canSubmit,
        ),
      );
    }

    children.add(const SizedBox(height: 14));
    if (items == null && _error == null) {
      children.add(const LinearProgressIndicator());
    } else if (items == null) {
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _busy ? null : () => unawaited(_load()),
            child: const Text('重试'),
          ),
        ),
      );
    } else if (items.isEmpty) {
      children.add(
        Text(
          '还没有档期。点击「新建档期」设置可预约时间。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
      );
    } else {
      for (final slot in items) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ScheduleCard(
              slot: slot,
              busy: _busy,
              onDelete: () => unawaited(_confirmDelete(slot)),
            ),
          ),
        );
      }
    }
    return children;
  }

  Widget _buildForm(
    ColorScheme scheme,
    TextTheme textTheme,
    ({String start, String end})? range,
    bool startsInFuture,
    String? formError,
    bool canSubmit,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '新建档期',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: CoslinkSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 13,
                child: AppTextField(
                  label: '日期 yyyy-MM-dd',
                  controller: _dateController,
                  enabled: !_busy,
                  maxLength: 10,
                  maxLines: 1,
                  onChanged: (value) => setState(() => _date = value),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 10,
                child: AppTextField(
                  label: '开始 HH:mm',
                  controller: _timeController,
                  enabled: !_busy,
                  maxLength: 5,
                  maxLines: 1,
                  onChanged: (value) => setState(() => _time = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                flex: 12,
                child: AppTextField(
                  label: '时长（分钟）',
                  controller: _durationController,
                  enabled: !_busy,
                  maxLength: 4,
                  maxLines: 1,
                  keyboardType: TextInputType.number,
                  onChanged: _onDurationChanged,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 13,
                child: Text(
                  '15–1440 分钟，不能超过 24 小时',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (range != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '本地时间：${formatTimeRange(range.start, range.end)}',
              style: textTheme.bodySmall?.copyWith(
                color: startsInFuture ? scheme.primary : scheme.error,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ],
          if (formError != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              formError,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.error,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            '关联服务',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('通用档期'),
                selected: _serviceId == 0,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _serviceId = 0),
              ),
              for (final service in _services)
                ChoiceChip(
                  label: Text(service.title),
                  selected: _serviceId == service.id,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _serviceId = service.id),
                ),
            ],
          ),
          if (_services.isEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '未读取到你的服务，仍可创建通用档期；也可先到「我的服务」发布服务。',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppTextField(
            label: '备注（可选，最多 255 字）',
            controller: _remarkController,
            enabled: !_busy,
            maxLength: 255,
            maxLines: 2,
            onChanged: (value) => setState(() => _remark = value),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: canSubmit ? () => unawaited(_submit()) : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_busy ? '正在保存…' : '发布档期'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.slot,
    required this.busy,
    required this.onDelete,
  });

  final OwnedSchedule slot;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final serviceTitle = slot.serviceTitle?.trim() ?? '';
    final booked = slot.booked;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  formatTimeRange(slot.startAt, slot.endAt),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: booked
                      ? scheme.secondaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                  border: Border.all(
                    color: booked
                        ? scheme.primary.withAlpha(60)
                        : scheme.outline,
                  ),
                ),
                child: Text(
                  booked ? '已预约' : '可预约',
                  style: textTheme.labelMedium?.copyWith(
                    color: booked
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${slot.minutes} 分钟  ·  ${serviceTitle.isEmpty ? '通用档期' : serviceTitle}',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (slot.remark.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              slot.remark,
              style: textTheme.bodySmall?.copyWith(height: 1.5),
            ),
          ],
          if (booked) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '预约编号 ${slot.bookingNo ?? ''}',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: (!busy && !booked) ? onDelete : null,
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              child: Text(booked ? '已有预约，不可删除' : '删除档期'),
            ),
          ),
        ],
      ),
    );
  }
}
