import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';
import '../messages/chat_screen.dart';
import '../reviews/review_models.dart';
import '../reviews/review_repository.dart';
import '../reviews/review_widgets.dart';
import 'booking_models.dart';
import 'booking_repository.dart';
import 'booking_status_badge.dart';

/// 预约详情：状态机动作（幂等键）、进度时间线、关键时间与站内私信入口。
class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.bookingId});

  final int bookingId;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  BookingDetail? _detail;
  String? _error;
  String? _actionError;
  String? _notice;
  bool _busy = false;
  bool _contacting = false;
  String? _contactError;
  BookingAction? _pending;
  String _pendingReason = '';
  // 每个动作单独一个幂等键：重试（含 401 / 网络错误）复用，状态冲突时丢弃。
  final Map<String, String> _actionKeys = <String, String>{};
  final TextEditingController _reviewController = TextEditingController();
  int _reviewRating = 0;
  bool _submittingReview = false;
  String? _reviewError;
  String? _reviewKey;
  int _generation = 0;

  bool _authObserved = false;
  bool _lastSignedIn = false;
  bool _lastRestoring = true;

  @override
  void dispose() {
    _generation++;
    _reviewController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;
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
      _error = null;
      _actionError = null;
      _notice = null;
      _contactError = null;
      _busy = false;
      _contacting = false;
      _pending = null;
      _pendingReason = '';
      _actionKeys.clear();
      _reviewRating = 0;
      _reviewController.clear();
      _reviewError = null;
      _submittingReview = false;
      _reviewKey = null;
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
      final loaded = await BookingRepository(auth.repository)
          .detail(widget.bookingId);
      if (!mounted || generation != _generation) return;
      setState(() {
        _detail = loaded;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = failureMessage(error));
    }
  }

  Future<void> _perform(BookingAction action, String reason) async {
    if (_busy) return;
    final target = _pending ?? action;
    final auth = context.auth;
    final key = _actionKeys.putIfAbsent(target.key, newIdempotencyKey);
    setState(() {
      _busy = true;
      _actionError = null;
      _notice = null;
      _pending = null;
    });
    try {
      final updated = await BookingRepository(auth.repository)
          .transition(widget.bookingId, target.key, reason, key);
      if (!mounted) return;
      _actionKeys.remove(target.key);
      setState(() {
        _detail = updated;
        _pending = null;
        _pendingReason = '';
        _notice = '已${target.label}';
      });
    } catch (error) {
      if (!mounted) return;
      final conflict =
          error is ApiException && (error.status == 409 || error.status == 404);
      setState(() {
        _actionError = failureMessage(error);
        if (conflict) {
          _pending = null;
          _pendingReason = '';
        }
      });
      if (conflict) {
        _actionKeys.remove(target.key);
        unawaited(_load());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _promptAction(BookingAction action) async {
    if (_busy) return;
    _pending = action;
    _pendingReason = '';
    if (action.allowsReason) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              final canConfirm =
                  !_busy &&
                  (!action.requiresReason || _pendingReason.trim().isNotEmpty);
              return AlertDialog(
                title: Text(action.label),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      action.requiresReason
                          ? '请填写原因（1–500 字），将记录在预约日志中并通知对方。'
                          : '可填写原因（最多 500 字）；留空时由系统记录默认原因。',
                      style: TextStyle(
                        color: Theme.of(dialogContext)
                            .colorScheme
                            .onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      label: action.requiresReason ? '原因（必填）' : '原因（可选）',
                      enabled: !_busy,
                      maxLength: 500,
                      maxLines: 3,
                      onChanged: (value) {
                        _pendingReason = value;
                        setDialogState(() {});
                      },
                    ),
                  ],
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: _busy || _submittingReview
                        ? null
                        : () {
                            _pending = null;
                            _pendingReason = '';
                            Navigator.of(dialogContext).pop(false);
                          },
                    child: const Text('暂不操作'),
                  ),
                  TextButton(
                    onPressed: canConfirm
                        ? () {
                            _pending = action;
                            Navigator.of(dialogContext).pop(true);
                          }
                        : null,
                    child: Text('确认${action.label}'),
                  ),
                ],
              );
            },
          );
        },
      );
      if (!mounted) return;
      if (confirmed == true) {
        await _perform(action, _pendingReason);
      } else {
        _pending = null;
        _pendingReason = '';
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${action.label}？'),
          content: const Text('确认后将更新预约状态并通知对方。'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                _pending = null;
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                _pending = action;
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('确认'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    if (confirmed == true) {
      await _perform(action, '');
    } else {
      _pending = null;
      _pendingReason = '';
    }
  }

  Future<void> _submitReview() async {
    if (_submittingReview || _busy) return;
    final generation = ++_generation;
    final content = _reviewController.text.trim();
    if (_reviewRating < 1 || _reviewRating > 5) {
      setState(() => _reviewError = '请先选择 1–5 星评分');
      return;
    }
    if (content.isEmpty) {
      setState(() => _reviewError = '请填写评价内容（1–500 字）');
      return;
    }
    if (content.runes.length > 500) {
      setState(() => _reviewError = '评价内容不能超过 500 字');
      return;
    }
    final auth = context.auth;
    if (!auth.state.signedIn || auth.state.restoring) {
      setState(() => _reviewError = '登录状态已变化，请重新登录后再评价');
      return;
    }
    // 幂等键：同内容重试（含网络错误 / 401 重放）复用；内容变化或状态冲突时换新键。
    final key = _reviewKey ??= newIdempotencyKey();
    setState(() {
      _submittingReview = true;
      _reviewError = null;
      _notice = null;
    });
    try {
      final updated = await ReviewRepository(auth.repository).submit(
        widget.bookingId,
        rating: _reviewRating,
        content: content,
        idempotencyKey: key,
      );
      if (!mounted || generation != _generation) return;
      _reviewKey = null;
      _reviewRating = 0;
      _reviewController.clear();
      setState(() {
        _detail = updated;
        _notice = '评价已提交，感谢你的反馈';
        _reviewError = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      final conflict =
          error is ApiException && (error.status == 409 || error.status == 404);
      setState(() {
        _reviewError = failureMessage(error);
        if (conflict) _reviewKey = null;
      });
      if (conflict) {
        unawaited(_load());
      }
    } finally {
      if (mounted) {
        setState(() => _submittingReview = false);
      }
    }
  }

  Future<void> _contact(int peerId) async {
    if (_contacting || _busy) return;
    final auth = context.auth;
    setState(() {
      _contacting = true;
      _contactError = null;
    });
    try {
      // POST /conversations 会复用双方已有会话，再进入全屏聊天页。
      final data = await auth.repository.authorized(
        'conversations',
        method: 'POST',
        body: <String, dynamic>{'peer_id': peerId},
      );
      final cid = asInt(data['id']);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(conversationId: cid),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _contactError = failureMessage(error));
    } finally {
      if (mounted) {
        setState(() => _contacting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.auth.state;
    final item = _detail;
    final userId = state.user?.id;
    final isCustomer =
        userId != null && item != null && userId == item.customer.id;
    final isCreator =
        userId != null && item != null && userId == item.creator.id;
    final actions = item == null
        ? const <BookingAction>[]
        : availableBookingActions(
            item.status,
            isCustomer: isCustomer,
            isCreator: isCreator,
          );
    final peerId = item == null
        ? null
        : (isCustomer
              ? item.creator.id
              : (isCreator ? item.customer.id : null));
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
          '登录后即可查看预约详情并处理预约。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
        const SizedBox(height: 14),
        const AuthForm(),
      ]);
    } else if (item == null && _error != null) {
      children.addAll(<Widget>[
        Text(_error!, style: TextStyle(color: scheme.error, height: 1.5)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _busy ? null : () => unawaited(_load()),
            child: const Text('重试'),
          ),
        ),
      ]);
    } else if (item == null) {
      children.add(const LinearProgressIndicator());
    } else {
      children.addAll(
        _buildContent(
          context,
          scheme,
          item,
          actions,
          peerId,
          isCustomer: isCustomer,
          isCreator: isCreator,
        ),
      );
    }

    return PopScope(
      canPop: !_busy && !_contacting && !_submittingReview,
      child: DetailScaffold(title: '预约详情', children: children),
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    ColorScheme scheme,
    BookingDetail item,
    List<BookingAction> actions,
    int? peerId, {
    required bool isCustomer,
    required bool isCreator,
  }) {
    final textTheme = Theme.of(context).textTheme;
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
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    item.bookingNo,
                    style: textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(width: CoslinkSpace.sm),
                BookingStatusBadge(status: item.status),
              ],
            ),
            const SizedBox(height: CoslinkSpace.md),
            Text(
              item.serviceTitle,
              style: textTheme.headlineSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                height: 1.2,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              '${item.packageName}  ·  ${item.quote}  ·  ${item.durationMinutes} 分钟',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: CoslinkSpace.xs),
            Text(
              formatTimeRange(item.bookingStartAt, item.bookingEndAt),
              style: textTheme.titleMedium?.copyWith(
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
    if (_notice != null) {
      children.add(const SizedBox(height: 12));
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
    if (_actionError != null) {
      children.add(const SizedBox(height: 10));
      children.add(
        Text(_actionError!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
    }
    if (_error != null) {
      children.add(const SizedBox(height: 10));
      children.add(
        Text(_error!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
    }

    children.add(const SizedBox(height: 14));
    children.add(
      _SectionCard(
        title: '预约信息',
        children: <Widget>[
          _InfoRow(
            label: '服务城市',
            value: item.city.trim().isEmpty ? '—' : item.city,
          ),
          _InfoRow(label: '服务方式', value: serviceModeLabel(item.serviceMode)),
          _InfoRow(label: '下单时间', value: formatDateTime(item.createdAt)),
          _InfoRow(label: '最近更新', value: formatDateTime(item.updatedAt)),
        ],
      ),
    );

    children.add(const SizedBox(height: 12));
    final creatorName = item.creator.name.trim().isEmpty
        ? '—'
        : item.creator.name;
    final creatorValue =
        '$creatorName${item.creator.role.trim().isNotEmpty ? '  ·  ${item.creator.role}' : ''}';
    children.add(
      _SectionCard(
        title: '联系人与备注',
        children: <Widget>[
          _InfoRow(label: '联系人', value: item.contact.name),
          _InfoRow(label: '联系电话', value: item.contact.phone),
          _InfoRow(
            label: '客户',
            value: item.customer.name.trim().isEmpty ? '—' : item.customer.name,
          ),
          _InfoRow(label: '创作者', value: creatorValue),
          if (item.customerNote.trim().isNotEmpty) ...<Widget>[
            Divider(height: 18, color: scheme.outline),
            Text(
              '客户备注',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.customerNote,
              style: textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ],
        ],
      ),
    );

    if (peerId != null) {
      children.add(const SizedBox(height: 12));
      children.add(
        _SectionCard(
          title: '站内私信',
          children: <Widget>[
            Text(
              '有细节需要确认？在站内私信里与对方沟通，消息会保留在「消息 → 私信」中。',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            if (_contacting) const LinearProgressIndicator(),
            if (_contactError != null)
              Text(
                _contactError!,
                style: TextStyle(color: scheme.error, height: 1.5),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: (!_busy && !_contacting)
                    ? () => unawaited(_contact(peerId))
                    : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_contacting ? '正在打开会话…' : '联系对方'),
              ),
            ),
          ],
        ),
      );
    }

    if (item.reason.trim().isNotEmpty) {
      children.add(const SizedBox(height: 12));
      children.add(
        _SectionCard(
          title: '原因 / 平台说明',
          children: <Widget>[
            Text(
              item.reason,
              style: textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ],
        ),
      );
    }

    final stamps = <MapEntry<String, String>>[
      if (item.acceptedAt != null)
        MapEntry<String, String>('接受时间', item.acceptedAt!),
      if (item.startedAt != null)
        MapEntry<String, String>('开始时间', item.startedAt!),
      if (item.completedAt != null)
        MapEntry<String, String>('完成时间', item.completedAt!),
      if (item.cancelledAt != null)
        MapEntry<String, String>('取消时间', item.cancelledAt!),
      if (item.disputedAt != null)
        MapEntry<String, String>('争议时间', item.disputedAt!),
    ];
    if (stamps.isNotEmpty) {
      children.add(const SizedBox(height: 12));
      children.add(
        _SectionCard(
          title: '关键时间',
          children: <Widget>[
            for (final stamp in stamps)
              _InfoRow(label: stamp.key, value: formatDateTime(stamp.value)),
          ],
        ),
      );
    }

    final review = item.review;
    if (review != null) {
      children.add(const SizedBox(height: 12));
      children.add(_buildReviewResult(context, scheme, review));
    } else if (item.status == 'COMPLETED') {
      if (isCustomer &&
          item.reviewableByCustomer(context.auth.state.user?.id)) {
        children.add(const SizedBox(height: 12));
        children.add(_buildReviewForm(context, scheme));
      } else if (isCreator) {
        children.add(const SizedBox(height: 12));
        children.add(
          _SectionCard(
            title: '服务评价',
            children: <Widget>[
              Text(
                '服务已完成，等待客户评价。客户提交后会显示在这里，并同步到服务详情与你的公开主页。',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant, height: 1.55),
              ),
            ],
          ),
        );
      }
    }

    if (actions.isNotEmpty) {
      children.add(const SizedBox(height: CoslinkSpace.lg));
      children.add(
        Text(
          '可执行操作',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
      children.add(const SizedBox(height: CoslinkSpace.md));
      children.add(
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: <Widget>[
            for (var i = 0; i < actions.length; i++)
              if (i == 0)
                FilledButton(
                  onPressed: _busy || _submittingReview
                      ? null
                      : () => unawaited(_promptAction(actions[i])),
                  child: Text(actions[i].label),
                )
              else
                OutlinedButton(
                  onPressed: _busy || _submittingReview
                      ? null
                      : () => unawaited(_promptAction(actions[i])),
                  child: Text(actions[i].label),
                ),
          ],
        ),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        Text(
          '操作由服务端按身份与状态校验；拒绝和争议需要填写原因。',
          style: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      );
    }

    children.add(const SizedBox(height: 12));
    children.add(
      _SectionCard(
        title: '进度时间线',
        children: <Widget>[
          if (item.logs.isEmpty)
            Text('暂无进度记录', style: TextStyle(color: scheme.onSurfaceVariant))
          else
            for (var i = 0; i < item.logs.length; i++) ...<Widget>[
              if (i > 0) Divider(height: 20, color: scheme.outline),
              _TimelineEntry(log: item.logs[i]),
            ],
        ],
      ),
    );
    return children;
  }

  Widget _buildReviewResult(
    BuildContext context,
    ColorScheme scheme,
    BookingReview review,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final reason = review.hiddenReason?.trim() ?? '';
    return _SectionCard(
      title: '服务评价',
      children: <Widget>[
        Row(
          children: <Widget>[
            ReviewRatingStars(rating: review.rating.toDouble(), size: 20),
            const SizedBox(width: 8),
            Text(
              '${review.rating} 星',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: review.hidden
                    ? scheme.error.withAlpha(
                        scheme.brightness == Brightness.dark ? 36 : 22,
                      )
                    : scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                border: Border.all(
                  color: review.hidden
                      ? scheme.error.withAlpha(70)
                      : scheme.primary.withAlpha(60),
                ),
              ),
              child: Text(
                review.hidden ? '已被平台隐藏' : '已公开展示',
                style: textTheme.labelMedium?.copyWith(
                  color: review.hidden
                      ? scheme.error
                      : scheme.onSecondaryContainer,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          review.content,
          style: textTheme.bodyMedium?.copyWith(height: 1.6),
        ),
        if (review.hidden) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            reason.isEmpty ? '该评价已被平台隐藏，不再公开展示，也不计入服务评分。' : '隐藏原因：$reason',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.error,
              height: 1.5,
            ),
          ),
        ] else ...<Widget>[
          const SizedBox(height: 8),
          Text(
            '评价已展示在服务详情，并计入创作者评分。',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '评价时间：${formatDateTime(review.createdAt)}',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildReviewForm(BuildContext context, ColorScheme scheme) {
    final textTheme = Theme.of(context).textTheme;
    final content = _reviewController.text.trim();
    final canSubmit =
        !_submittingReview &&
        !_busy &&
        !_contacting &&
        _reviewRating >= 1 &&
        _reviewRating <= 5 &&
        content.isNotEmpty;
    return _SectionCard(
      title: '评价服务',
      children: <Widget>[
        Text(
          '服务已完成，给这次体验打个分吧。评价提交后将展示在服务详情，并计入创作者评分，且不可修改或删除。',
          style: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 14),
        RatingInput(
          value: _reviewRating,
          enabled: !_submittingReview,
          onChanged: (value) {
            if (_submittingReview) return;
            setState(() {
              _reviewRating = value;
              _reviewError = null;
              _reviewKey = null;
            });
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: '评价内容（1–500 字）',
          controller: _reviewController,
          enabled: !_submittingReview,
          maxLines: 4,
          hintText: '聊聊服务态度、专业度与沟通体验…',
          onChanged: (_) {
            if (_submittingReview) return;
            setState(() {
              _reviewError = null;
              _reviewKey = null;
            });
          },
        ),
        Text('${content.runes.length} / 500', textAlign: TextAlign.end),
        if (_reviewError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _reviewError!,
            style: TextStyle(color: scheme.error, height: 1.5),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: canSubmit ? () => unawaited(_submitReview()) : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: _submittingReview
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('提交评价'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '请完成评分并填写 1–500 字评价内容；提交后不可修改，如被平台隐藏会在此处告知原因。',
          style: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: CoslinkSpace.md),
          for (var i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({required this.log});

  final BookingLog log;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final operator = log.operator.trim();
    final transition = log.action == 'review'
        ? '已评价'
        : log.oldStatus != null
        ? '${bookingStatusLabel(log.oldStatus!)} → ${bookingStatusLabel(log.newStatus)}'
        : bookingStatusLabel(log.newStatus);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                bookingActionLabel(log.action) +
                    (operator.isNotEmpty
                        ? '  ·  ${bookingOperatorLabel(operator)}'
                        : ''),
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatDateTime(log.createdAt),
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          transition,
          style: textTheme.bodySmall?.copyWith(color: scheme.primary),
        ),
        if (log.action != 'review' && log.remark.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            '备注：${log.remark}',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }
}
