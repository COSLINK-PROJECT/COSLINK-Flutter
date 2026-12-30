import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/models/service_models.dart';
import '../../core/repositories/creator_repository.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import 'market_repository.dart';
import 'service_owner_repository.dart';

class ServiceEditScreen extends StatefulWidget {
  const ServiceEditScreen({
    super.key,
    this.serviceId = 0,
    this.creatorProfileId = 0,
  });

  final int serviceId;
  final int creatorProfileId;

  @override
  State<ServiceEditScreen> createState() => _ServiceEditScreenState();
}

class _ServiceEditScreenState extends State<ServiceEditScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final _area = TextEditingController();
  final List<_PackageDraft> _packages = [];
  final List<_PackageDraft> _retiredPackages = [];

  List<Creator> _profiles = const [];
  List<Category> _categories = const [];
  OwnedService? _existing;
  bool _started = false;
  bool _seeded = false;
  bool _loaded = false;
  bool _busy = false;
  String? _loadError;
  String? _saveError;
  int _generation = 0;

  int _profileId = 0;
  int _categoryId = 0;
  String _mode = 'flexible';

  @override
  void initState() {
    super.initState();
    _profileId = widget.creatorProfileId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      _load();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _cityController.dispose();
    _area.dispose();
    for (final pkg in _packages) {
      pkg.dispose();
    }
    for (final pkg in _retiredPackages) {
      pkg.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final auth = context.auth.repository;
    setState(() {
      _loadError = null;
      _loaded = false;
    });
    try {
      final profiles = (await CreatorRepository(auth).mine()).profiles;
      final categories = await MarketRepository(auth).categories();
      OwnedService? current;
      if (widget.serviceId > 0) {
        final owned = await ServiceOwnerRepository(auth).mine();
        for (final item in owned) {
          if (item.id == widget.serviceId) {
            current = item;
            break;
          }
        }
      }
      if (!mounted || generation != _generation) return;
      if (widget.serviceId > 0 && current == null) {
        setState(() {
          _profiles = profiles;
          _categories = categories;
          _existing = null;
          _loadError = '服务不存在或已被删除';
          _loaded = false;
        });
        return;
      }
      setState(() {
        _profiles = profiles;
        _categories = categories;
        _existing = current;
        _seedForm(current);
        _loaded = true;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadError = failureMessage(error);
        _loaded = false;
      });
    }
  }

  void _seedForm(OwnedService? current) {
    if (_seeded) return;
    if (current != null) {
      _profileId = current.creatorProfileId;
      _categoryId = current.categoryId;
      _titleController.text = current.title;
      _descriptionController.text = current.description;
      _cityController.text = current.city;
      _area.text = current.area;
      _mode = current.serviceMode;
      _packages.clear();
      for (final pkg in current.packages) {
        _packages.add(
          _PackageDraft(
            name: pkg.name,
            description: pkg.description,
            price: yuan(pkg.priceFen),
            minutes: pkg.durationMinutes.toString(),
          ),
        );
      }
      if (_packages.isEmpty) _packages.add(_PackageDraft());
    } else {
      _packages.add(_PackageDraft());
      if (_profileId == 0 && _profiles.length == 1) {
        _profileId = _profiles.first.id;
      }
      if (_cityController.text.trim().isEmpty) {
        final chosen = _chosenProfile;
        if (chosen != null) _cityController.text = chosen.city;
      }
    }
    _seeded = true;
  }

  Creator? get _chosenProfile {
    for (final profile in _profiles) {
      if (profile.id == _profileId) return profile;
    }
    return null;
  }

  String? get _creatorType => _existing?.creatorType ?? _chosenProfile?.type;

  List<Category> get _availableCategories {
    final type = _creatorType;
    if (type == null) return const <Category>[];
    return _categories
        .where((category) => category.creatorType == type)
        .toList(growable: false);
  }

  Category? get _selectedCategory {
    for (final option in _availableCategories) {
      if (option.id == _categoryId) return option;
    }
    return null;
  }

  String? _packageError(_PackageDraft pkg) {
    if (pkg.nameController.text.trim().isEmpty) return '请填写套餐名称';
    if (priceFenFromInput(pkg.priceController.text) == null) {
      return '价格应为 0–999999.99 元的金额，最多两位小数';
    }
    final minutes = int.tryParse(pkg.minutesController.text.trim());
    if (minutes == null || minutes < 15 || minutes > 1440) {
      return '时长应为 15–1440 分钟';
    }
    return null;
  }

  bool _packageHasContent(_PackageDraft pkg) =>
      pkg.nameController.text.trim().isNotEmpty ||
      pkg.priceController.text.trim().isNotEmpty ||
      pkg.minutesController.text.trim().isNotEmpty;

  bool get _hasDuplicateNames {
    final names = _packages
        .map((pkg) => pkg.nameController.text.trim())
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    return names.length != names.toSet().length;
  }

  bool get _packagesValid =>
      _packages.isNotEmpty &&
      _packages.length <= 5 &&
      !_hasDuplicateNames &&
      _packages.every((pkg) => _packageError(pkg) == null);

  bool get _formValid {
    final category = _selectedCategory;
    return _loaded &&
        !_busy &&
        _profileId != 0 &&
        _creatorType != null &&
        category != null &&
        _titleController.text.trim().isNotEmpty &&
        _descriptionController.text.trim().isNotEmpty &&
        _cityController.text.trim().isNotEmpty &&
        _packagesValid;
  }

  void _addPackage() {
    if (_busy || _packages.length >= 5) return;
    setState(() {
      _packages.add(_PackageDraft());
    });
  }

  void _removePackage(int index) {
    if (_busy || _packages.length <= 1) return;
    if (index < 0 || index >= _packages.length) return;
    setState(() {
      _retiredPackages.add(_packages.removeAt(index));
    });
  }

  Future<void> _save() async {
    final category = _selectedCategory;
    if (!_formValid || category == null || _busy) return;
    final payload = <String, dynamic>{
      'creator_profile_id': _profileId,
      'category_id': category.id,
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'city': _cityController.text.trim(),
      'service_area': _area.text.trim(),
      'service_mode': _mode,
      'packages': [
        for (final pkg in _packages)
          {
            'name': pkg.nameController.text.trim(),
            'description': pkg.descriptionController.text.trim(),
            'price_fen': priceFenFromInput(pkg.priceController.text)!,
            'duration_minutes': int.parse(pkg.minutesController.text.trim()),
          },
      ],
    };
    final owner = ServiceOwnerRepository(context.auth.repository);
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      if (widget.serviceId > 0) {
        await owner.update(widget.serviceId, payload);
      } else {
        await owner.create(payload);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _saveError = failureMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DetailScaffold(
      title: widget.serviceId > 0 ? '编辑服务' : '发布新服务',
      children: [
        if (_loadError != null)
          _LoadErrorCard(message: _loadError!, onRetry: _load)
        else if (!_loaded)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else
          ..._buildForm(context, scheme),
      ],
    );
  }

  List<Widget> _buildForm(BuildContext context, ColorScheme scheme) {
    final existing = _existing;
    final chosen = _chosenProfile;
    final available = _availableCategories;
    final duplicateNames = _hasDuplicateNames;
    return [
      Text('发布身份', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      if (existing != null)
        Text(
          '${creatorRoleLabel(existing.creatorType)}  ·  ${chosen?.name ?? '主页 #${existing.creatorProfileId}'}',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        )
      else if (_profiles.length <= 1)
        Text(
          chosen != null ? '${chosen.role}  ·  ${chosen.name}' : '请先通过创作者审核',
          style: TextStyle(
            color: chosen != null ? scheme.onSurface : scheme.onSurfaceVariant,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final profile in _profiles)
              FilterChip(
                label: Text('${profile.role} · ${profile.name}'),
                selected: _profileId == profile.id,
                onSelected: _busy
                    ? null
                    : (_) => setState(() {
                        _profileId = profile.id;
                        _categoryId = 0;
                      }),
              ),
          ],
        ),
      const SizedBox(height: 18),
      Text('服务分类', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      if (available.isEmpty)
        Text(
          '该身份暂无可用的启用分类',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in available)
              FilterChip(
                label: Text(option.name),
                selected: _categoryId == option.id,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _categoryId = option.id),
              ),
          ],
        ),
      const SizedBox(height: 16),
      AppTextField(
        label: '服务标题',
        controller: _titleController,
        enabled: !_busy,
        maxLength: 100,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      AppTextField(
        label: '服务说明',
        controller: _descriptionController,
        enabled: !_busy,
        maxLength: 2000,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      AppTextField(
        label: '服务城市',
        controller: _cityController,
        enabled: !_busy,
        maxLength: 100,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 18),
      AppTextField(
        label: '服务范围（选填，如市区上门、全国寄送）',
        controller: _area,
        enabled: !_busy,
        maxLength: 100,
      ),
      const SizedBox(height: 18),
      Text('服务方式', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in serviceModes.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: _mode == entry.key,
              onSelected: _busy
                  ? null
                  : (_) => setState(() => _mode = entry.key),
            ),
        ],
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(
            child: Text('服务套餐（1–5 个）', style: _sectionTitleStyle(scheme)),
          ),
          TextButton(
            onPressed: !_busy && _packages.length < 5 ? _addPackage : null,
            child: const Text('添加套餐'),
          ),
        ],
      ),
      const SizedBox(height: 6),
      for (var index = 0; index < _packages.length; index++)
        Padding(
          key: ObjectKey(_packages[index]),
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildPackageCard(scheme, index, _packages[index]),
        ),
      if (duplicateNames) ...[
        Text(
          '套餐名称不能重复',
          style: TextStyle(
            color: scheme.error,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (_saveError != null) ...[
        Text(
          _saveError!,
          style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 10),
      ],
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _formValid ? _save : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: const RoundedRectangleBorder(
              borderRadius: CoslinkRadius.controlAll,
            ),
          ),
          child: Text(
            _busy ? '正在保存…' : (widget.serviceId > 0 ? '保存修改' : '创建服务草稿'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        '保存后服务为草稿状态，可在「我的服务」上传封面、案例图并提交审核。',
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.55,
        ),
      ),
    ];
  }

  Widget _buildPackageCard(ColorScheme scheme, int index, _PackageDraft pkg) {
    final error = _packageHasContent(pkg) ? _packageError(pkg) : null;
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
            children: [
              Expanded(
                child: Text(
                  '套餐 ${index + 1}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (_packages.length > 1)
                TextButton(
                  onPressed: _busy ? null : () => _removePackage(index),
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: const Text('删除'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AppTextField(
            label: '套餐名称',
            controller: pkg.nameController,
            enabled: !_busy,
            maxLength: 100,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          AppTextField(
            label: '套餐说明（选填）',
            controller: pkg.descriptionController,
            enabled: !_busy,
            maxLength: 500,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: '价格（元）',
                  controller: pkg.priceController,
                  enabled: !_busy,
                  maxLength: 9,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  label: '时长（分钟）',
                  controller: pkg.minutesController,
                  enabled: !_busy,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
                    final limited = digits.length > 4
                        ? digits.substring(0, 4)
                        : digits;
                    if (limited != value) {
                      pkg.minutesController.value = TextEditingValue(
                        text: limited,
                        selection: TextSelection.collapsed(
                          offset: limited.length,
                        ),
                      );
                    }
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error,
              style: TextStyle(color: scheme.error, fontSize: 12, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

TextStyle _sectionTitleStyle(ColorScheme scheme) => TextStyle(
  color: scheme.onSurface,
  fontSize: 16,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.1,
);

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
        children: [
          Text(
            message,
            style: TextStyle(
              color: scheme.error,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}

class _PackageDraft {
  _PackageDraft({
    String name = '',
    String description = '',
    String price = '',
    String minutes = '',
  }) : nameController = TextEditingController(text: name),
       descriptionController = TextEditingController(text: description),
       priceController = TextEditingController(text: price),
       minutesController = TextEditingController(text: minutes);

  final TextEditingController nameController;
  final TextEditingController descriptionController;
  final TextEditingController priceController;
  final TextEditingController minutesController;

  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    priceController.dispose();
    minutesController.dispose();
  }
}
