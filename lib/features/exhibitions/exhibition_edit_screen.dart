import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/photo_picker.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'exhibition_repository.dart';

class ExhibitionEditScreen extends StatefulWidget {
  const ExhibitionEditScreen({super.key, this.initial});
  final Exhibition? initial;
  @override
  State<ExhibitionEditScreen> createState() => _Editor();
}

class _Editor extends State<ExhibitionEditScreen> {
  late final fields = [
    widget.initial?.title,
    widget.initial?.organizerName,
    widget.initial?.venueName,
    widget.initial?.address,
    widget.initial?.latitude?.toStringAsFixed(7),
    widget.initial?.longitude?.toStringAsFixed(7),
    widget.initial?.officialUrl,
    widget.initial?.description,
  ].map((s) => TextEditingController(text: s)).toList();
  late final tomorrow = DateTime.now().add(const Duration(days: 1));
  late DateTime start =
      widget.initial?.startAt?.toLocal() ??
      DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10);
  late DateTime end =
      widget.initial?.endAt?.toLocal() ?? start.add(const Duration(hours: 8));
  late String? city = widget.initial?.cityCode;
  late Future<List<ExhibitionCity>> cities;
  bool started = false, busy = false, remove = false;
  Uint8List? image;
  String? error;
  ExhibitionRepository get repo =>
      ExhibitionRepository(context.auth.repository);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started &&
        context.auth.state.signedIn &&
        !context.auth.state.restoring) {
      started = true;
      cities = repo.cities();
    }
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> pick(bool from) async {
    final current = from ? start : end;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1970),
      lastDate: DateTime(9999, 12, 31),
      helpText: from ? '开始日期' : '结束日期',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: from ? '开始时间' : '结束时间',
    );
    if (time == null || !mounted) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (from) {
        start = value;
        if (!end.isAfter(start)) end = start.add(const Duration(hours: 8));
      } else {
        end = value;
      }
    });
  }

  Future<void> save() async {
    if (busy) return;
    final data = fields.map((c) => c.text.trim()).toList();
    final lat = parseExhibitionCoordinate(data[4], latitude: true),
        lng = parseExhibitionCoordinate(data[5], latitude: false);
    String? issue;
    if (city == null || [0, 1, 2, 3, 7].any((i) => data[i].isEmpty)) {
      issue = '请填写活动名称、主办方、城市、场馆、地址和介绍';
    } else if (!end.isAfter(start) || !end.isAfter(DateTime.now())) {
      issue = '结束时间须晚于开始时间和当前时间';
    } else if ((data[4].isNotEmpty || data[5].isNotEmpty) &&
        (lat == null || lng == null)) {
      issue = '请同时填写有效的纬度和经度，最多 7 位小数';
    } else if (data[6].isNotEmpty && !isValidExhibitionUrl(data[6])) {
      issue = '请输入以 http:// 或 https:// 开头的有效链接';
    }
    setState(() {
      error = issue;
      busy = issue == null;
    });
    if (issue != null) return;
    final draft = ExhibitionDraft(
      title: data[0],
      organizerName: data[1],
      cityCode: city!,
      venueName: data[2],
      address: data[3],
      latitude: lat,
      longitude: lng,
      officialUrl: data[6],
      description: data[7],
      startAt: start,
      endAt: end,
    );
    final api = repo;
    final id = widget.initial?.id;
    bool saved = false;
    try {
      if (id == null) {
        await api.submit(draft, cover: image);
      } else {
        await api.update(id, draft);
        saved = true;
        if (image != null) {
          await api.uploadCover(id, image!);
        } else if (remove) {
          await api.removeCover(id);
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已提交审核，可在「我的漫展」查看进度')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '${saved ? '资料已提交，但封面未更新：' : ''}${failureMessage(e)}';
          busy = false;
        });
      }
    }
  }

  Widget field(int i, String label, int limit, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: CoslinkSpace.md),
    child: AppTextField(
      label: label,
      controller: fields[i],
      enabled: !busy,
      maxLength: limit,
      maxLines: lines,
      keyboardType: i == 4 || i == 5
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : null,
    ),
  );
  @override
  Widget build(BuildContext context) {
    final auth = context.auth.state;
    return DetailScaffold(
      title: widget.initial == null ? '提交漫展' : '编辑漫展',
      children: [
        if (auth.restoring)
          const LinearProgressIndicator()
        else if (!auth.signedIn)
          const AuthForm()
        else ...[
          Text(
            '活动以「用户提交」标注，审核通过后公开。时间按设备所在时区填写。',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: CoslinkSpace.xl),
          field(0, '活动名称', 180),
          field(1, '主办方', 120),
          for (final from in [true, false]) ...[
            OutlinedButton.icon(
              onPressed: busy ? null : () => pick(from),
              icon: const Icon(Icons.event_outlined),
              label: Text(
                '${from ? '开始' : '结束'} · ${(from ? start : end).year}年${formatDateTime((from ? start : end).toIso8601String())}',
              ),
            ),
            if (from) const SizedBox(height: CoslinkSpace.sm),
          ],
          const SizedBox(height: CoslinkSpace.md),
          FutureBuilder<List<ExhibitionCity>>(
            future: cities,
            builder: (context, s) {
              if (s.hasError) {
                return ErrorStateCard(
                  message: failureMessage(s.error!),
                  onRetry: () => setState(() => cities = repo.cities()),
                );
              }
              if (!s.hasData) return const LinearProgressIndicator();
              return DropdownButtonFormField<String>(
                initialValue: s.data!.any((c) => c.code == city) ? city : null,
                decoration: const InputDecoration(labelText: '活动城市'),
                items: [
                  for (final c in s.data!)
                    DropdownMenuItem(value: c.code, child: Text(c.name)),
                ],
                onChanged: busy ? null : (v) => city = v,
              );
            },
          ),
          const SizedBox(height: CoslinkSpace.md),
          field(2, '场馆名称', 180),
          field(3, '详细地址', 500, lines: 2),
          Row(
            children: [
              Expanded(child: field(4, '纬度（选填）', 12)),
              const SizedBox(width: 8),
              Expanded(child: field(5, '经度（选填）', 12)),
            ],
          ),
          field(6, '官方链接（选填）', 500),
          field(7, '活动介绍', 2000, lines: 5),
          if (image != null)
            PhotoPreview(image!)
          else if (!remove && widget.initial?.cover != null)
            RemoteOrDataImage(source: widget.initial!.cover),
          PhotoPicker(
            label: '选择封面（选填）',
            enabled: !busy,
            onPicked: (bytes) => setState(() {
              image = bytes;
              remove = false;
            }),
          ),
          if (image != null || (!remove && widget.initial?.cover != null))
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      image = null;
                      remove = widget.initial?.cover != null;
                    }),
              child: const Text('移除封面'),
            ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? '提交中…' : '提交审核'),
          ),
        ],
      ],
    );
  }
}
