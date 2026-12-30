import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';
import 'booking_detail_screen.dart';
import 'booking_models.dart';
import 'booking_repository.dart';
import 'schedule_repository.dart';

/// 创建预约：选择套餐与公开可约档期、填写联系人信息并幂等提交。
class BookingCreateScreen extends StatefulWidget {
  const BookingCreateScreen({super.key, required this.serviceId});

  final int serviceId;

  @override
  State<BookingCreateScreen> createState() => _BookingCreateScreenState();
}

class _BookingCreateScreenState extends State<BookingCreateScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  ServiceDetail? _detail;
  List<ScheduleSlot>? _slots;
  String? _loadError;
  String? _slotsError;
  String? _submitError;
  bool _busy = false;
  int _selectedPackageId = 0;
  int _selectedScheduleId = 0;
  String _contactName = '';
  String _contactPhone = '';
  String _note = '';
  String _key = newIdempotencyKey();
  bool _nameTouched = false;

  int _generation = 0;
  bool _authObserved = false;
  bool _lastSignedIn = false;
  bool _lastRestoring = true;

  @override
  void dispose() {
    _generation++;
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;

    // 联系人姓名默认取当前用户昵称；用户异步到达且尚未填写时补上。
    final nickname = state.user?.nickname ?? '';
    if (!_nameTouched && _contactName.isEmpty && nickname.isNotEmpty) {
      _contactName = nickname;
      _nameController.text = nickname;
      if (!_busy) _key = newIdempotencyKey();
    }

    if (_authObserved &&
        state.signedIn == _lastSignedIn &&
        state.restoring == _lastRestoring) {
      return;
    }
    _authObserved = true;
    _lastSignedIn = state.signedIn;
    _lastRestoring = state.restoring;
    if (state.signedIn && !state.restoring) {
      unawaited(_load(fromDependency: true));
    } else {
      _generation++;
      _detail = null;
      _slots = null;
      _loadError = null;
      _slotsError = null;
      _submitError = null;
      _busy = false;
    }
  }

  ServicePackage? _packageById(int id) {
    for (final pkg in _detail?.packages ?? const <ServicePackage>[]) {
      if (pkg.id == id) return pkg;
    }
    return null;
  }

  ScheduleSlot? _slotById(int id) {
    for (final slot in _slots ?? const <ScheduleSlot>[]) {
      if (slot.id == id) return slot;
    }
    return null;
  }

  bool get _mismatch {
    final pkg = _packageById(_selectedPackageId);
    final slot = _slotById(_selectedScheduleId);
    return pkg != null && slot != null && pkg.durationMinutes > slot.minutes;
  }

  bool get _canSubmit {
    final pkg = _packageById(_selectedPackageId);
    final slot = _slotById(_selectedScheduleId);
    if (_busy || _detail == null || pkg == null || slot == null || _mismatch) {
      return false;
    }
    final name = _contactName.trim();
    final phone = _contactPhone.trim();
    if (name.isEmpty || name.length > 60) return false;
    if (phone.isEmpty || phone.length > 40) return false;
    return _note.length <= 1000;
  }

  Future<void> _load({bool fromDependency = false}) async {
    if (!mounted) return;
    final auth = context.auth;
    if (!auth.state.signedIn || auth.state.restoring) return;
    final generation = ++_generation;
    final serviceId = widget.serviceId;
    void begin() {
      _loadError = null;
      if (_detail == null) _slots = null;
    }

    if (fromDependency) {
      begin();
    } else {
      setState(begin);
    }

    final ServiceDetail loaded;
    try {
      final envelope = await auth.repository.transport.request(
        'GET',
        'services/$serviceId',
      );
      loaded = ServiceDetail.fromJson(dataOf(envelope));
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _loadError = failureMessage(error));
      return;
    }
    if (!mounted || generation != _generation) return;

    final previousPackageId = _selectedPackageId;
    final nextPackageId =
        loaded.packages.any((pkg) => pkg.id == previousPackageId)
        ? previousPackageId
        : (loaded.packages.isEmpty ? 0 : loaded.packages.first.id);
    setState(() {
      _detail = loaded;
      if (nextPackageId != _selectedPackageId) {
        _selectedPackageId = nextPackageId;
        if (!_busy) _key = newIdempotencyKey();
      }
    });

    try {
      final loadedSlots = await ScheduleRepository(auth.repository)
          .publicSlots(loaded.creatorProfileId, serviceId: serviceId);
      if (!mounted || generation != _generation) return;
      final stillValid = loadedSlots.any(
        (slot) => slot.id == _selectedScheduleId,
      );
      setState(() {
        _slots = loadedSlots;
        _slotsError = null;
        if (!stillValid) {
          final hadSelection = _selectedScheduleId != 0;
          _selectedScheduleId = 0;
          if (hadSelection && !_busy) _key = newIdempotencyKey();
        }
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _slots = null;
        _slotsError = failureMessage(error);
      });
    }
  }

  void _selectPackage(int id) {
    if (_busy || _selectedPackageId == id) return;
    setState(() {
      _selectedPackageId = id;
      _key = newIdempotencyKey();
    });
  }

  void _selectSlot(int id) {
    if (_busy || _selectedScheduleId == id) return;
    setState(() {
      _selectedScheduleId = id;
      _key = newIdempotencyKey();
    });
  }

  void _onNameChanged(String value) {
    _nameTouched = true;
    setState(() {
      _contactName = value;
      if (!_busy) _key = newIdempotencyKey();
    });
  }

  void _onPhoneChanged(String value) {
    setState(() {
      _contactPhone = value;
      if (!_busy) _key = newIdempotencyKey();
    });
  }

  void _onNoteChanged(String value) {
    setState(() {
      _note = value;
      if (!_busy) _key = newIdempotencyKey();
    });
  }

  Future<void> _submit() async {
    final pkg = _packageById(_selectedPackageId);
    final slot = _slotById(_selectedScheduleId);
    if (!_canSubmit || pkg == null || slot == null) return;
    final auth = context.auth;
    setState(() {
      _busy = true;
      _submitError = null;
    });
    try {
      final created = await BookingRepository(auth.repository).create(
        serviceId: widget.serviceId,
        packageId: pkg.id,
        scheduleId: slot.id,
        contactName: _contactName,
        contactPhone: _contactPhone,
        note: _note,
        idempotencyKey: _key,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => BookingDetailScreen(bookingId: created.id),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final conflict = error is ApiException && error.status == 409;
      setState(() {
        _submitError = failureMessage(error);
        if (conflict) _key = newIdempotencyKey();
      });
      if (conflict) {
        // 档期已被占用：重新获取公开档期，失败时内联展示并可手动刷新。
        unawaited(_load());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final detail = _detail;
    final chosenPackage = _packageById(_selectedPackageId);
    final chosenSlot = _slotById(_selectedScheduleId);
    final mismatch =
        chosenPackage != null &&
        chosenSlot != null &&
        chosenPackage.durationMinutes > chosenSlot.minutes;
    final canSubmit = _canSubmit;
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
          '登录后即可选择套餐与档期并提交预约。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
        const SizedBox(height: 14),
        const AuthForm(),
      ]);
    } else if (_loadError != null) {
      children.addAll(<Widget>[
        Text(_loadError!, style: TextStyle(color: scheme.error, height: 1.5)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _busy ? null : () => unawaited(_load()),
            child: const Text('重试'),
          ),
        ),
      ]);
    } else if (detail == null) {
      children.add(const LinearProgressIndicator());
    } else {
      children.addAll(
        _buildContent(
          context,
          scheme,
          textTheme,
          detail,
          chosenPackage,
          chosenSlot,
          mismatch,
          canSubmit,
        ),
      );
    }

    // busy 时忽略返回（系统返回与应用栏返回按钮均被 PopScope 拦住）。
    return PopScope(
      canPop: !_busy,
      child: DetailScaffold(title: '预约服务', children: children),
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    ServiceDetail item,
    ServicePackage? chosenPackage,
    ScheduleSlot? chosenSlot,
    bool mismatch,
    bool canSubmit,
  ) {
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
              '${item.categoryName}  ·  ${serviceModeLabel(item.serviceMode)}',
              style: textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              item.title,
              style: textTheme.headlineSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                height: 1.2,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              '${item.displayName}  ·  ${item.city}',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: CoslinkSpace.xs),
            Text(
              item.quote,
              style: textTheme.titleLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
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
    if (_submitError != null) {
      children.add(const SizedBox(height: 12));
      children.add(
        Text(_submitError!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
    }

    children.add(const SizedBox(height: CoslinkSpace.xl));
    children.add(
      Text(
        '选择套餐',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    if (item.packages.isEmpty) {
      children.add(const SizedBox(height: CoslinkSpace.sm));
      children.add(
        Text(
          '该服务暂未配置可预约套餐。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
      );
    }
    for (final pkg in item.packages) {
      children.add(const SizedBox(height: 10));
      children.add(
        _SelectableCard(
          selected: pkg.id == _selectedPackageId,
          enabled: !_busy,
          onTap: () => _selectPackage(pkg.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      pkg.name,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    pkg.quote,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '时长 ${pkg.duration}${pkg.description.trim().isNotEmpty ? '  ·  ${pkg.description}' : ''}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    children.add(const SizedBox(height: CoslinkSpace.xl));
    children.add(
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '选择档期',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => unawaited(_load()),
            child: const Text('刷新档期'),
          ),
        ],
      ),
    );
    if (_slotsError != null) {
      children.add(const SizedBox(height: 8));
      children.add(
        Text(_slotsError!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _busy ? null : () => unawaited(_load()),
            child: const Text('重新加载档期'),
          ),
        ),
      );
    }
    final slots = _slots;
    if (slots == null && _slotsError == null) {
      children.add(const SizedBox(height: 10));
      children.add(const LinearProgressIndicator());
    } else if (slots != null && slots.isEmpty) {
      children.add(const SizedBox(height: 10));
      children.add(
        Text(
          '该服务暂无可预约时间，请稍后刷新或联系创作者。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
      );
    } else if (slots != null) {
      for (final slot in slots) {
        children.add(const SizedBox(height: 10));
        children.add(
          _SelectableCard(
            selected: slot.id == _selectedScheduleId,
            enabled: !_busy,
            onTap: () => _selectSlot(slot.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  formatTimeRange(slot.startAt, slot.endAt),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '可约 ${slot.minutes} 分钟${slot.remark.trim().isNotEmpty ? '  ·  ${slot.remark}' : ''}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }

    if (mismatch && chosenPackage != null && chosenSlot != null) {
      children.add(const SizedBox(height: 10));
      children.add(
        Text(
          '所选套餐需 ${chosenPackage.durationMinutes} 分钟，但该档期只有 ${chosenSlot.minutes} 分钟，请选择其他档期。',
          style: TextStyle(color: scheme.error, height: 1.5),
        ),
      );
    }

    children.add(const SizedBox(height: CoslinkSpace.xl));
    children.add(
      Text(
        '联系人信息',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    children.add(const SizedBox(height: CoslinkSpace.md));
    children.add(
      AppTextField(
        label: '联系人姓名',
        controller: _nameController,
        enabled: !_busy,
        maxLength: 60,
        maxLines: 1,
        onChanged: _onNameChanged,
      ),
    );
    children.add(const SizedBox(height: 10));
    children.add(
      AppTextField(
        label: '联系电话',
        controller: _phoneController,
        enabled: !_busy,
        maxLength: 40,
        maxLines: 1,
        keyboardType: TextInputType.phone,
        onChanged: _onPhoneChanged,
      ),
    );
    children.add(const SizedBox(height: 10));
    children.add(
      AppTextField(
        label: '给创作者的备注（可选）',
        controller: _noteController,
        enabled: !_busy,
        maxLength: 1000,
        maxLines: 3,
        onChanged: _onNoteChanged,
      ),
    );
    children.add(const SizedBox(height: 10));
    children.add(
      Text(
        '提交即生成预约单并通知创作者；对方接受后预约生效，可在「我的预约」查看进度。',
        style: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          height: 1.5,
        ),
      ),
    );
    children.add(const SizedBox(height: 14));
    children.add(
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: canSubmit ? () => unawaited(_submit()) : null,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(
            _busy
                ? '正在提交…'
                : (chosenPackage != null
                      ? '提交预约  ${chosenPackage.quote}'
                      : '提交预约'),
          ),
        ),
      ),
    );
    return children;
  }
}

class _SelectableCard extends StatelessWidget {
  const _SelectableCard({
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: CoslinkRadius.cardAll,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outline,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(CoslinkSpace.base),
          child: child,
        ),
      ),
    );
  }
}
