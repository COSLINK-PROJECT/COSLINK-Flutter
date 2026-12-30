import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../../shared/widgets/state_views.dart';
import 'product_repository.dart';
import 'product_widgets.dart';

/// 发布 / 编辑 / 查看商品：多图（最多 5 张）、保存草稿与提交审核。
/// 保存时先创建或更新草稿，再逐张上传待上传图片（成功一张即移出队列，失败重试不重复上传）。
class ProductEditScreen extends StatefulWidget {
  const ProductEditScreen({super.key, this.product});

  /// 来自「我的商品」的商品；为 null 表示发布新商品。
  final OwnedProduct? product;

  @override
  State<ProductEditScreen> createState() => _ProductEditScreenState();
}

class _ProductEditScreenState extends ProductState<ProductEditScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  int? _productId;
  int? _ownerId;
  int _categoryId = 0;
  String _tradeType = 'online';
  String _status = 'draft';
  String _reviewReason = '';
  List<ProductCategory>? _categories;
  List<ProductImage> _existingImages = const [];
  final List<Uint8List> _pendingImages = [];
  bool _busy = false;
  String? _activeAction;
  String? _error;
  String? _loadError;
  String? _notice;

  bool get _formEditable => _status != 'pending' && !_busy;
  bool get _imagesEditable => _formEditable && _status != 'published';
  int get _imageCount => _existingImages.length + _pendingImages.length;

  @override
  void dispose() {
    _titleController.dispose();
    _cityController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  void identityChanged() {
    _categories = null;
    _loadError = null;
    _error = null;
    _notice = null;
    _busy = false;
    _activeAction = null;
    if (!signedIn || restoring) return;
    final user = context.auth.state.user;
    if (_ownerId == null) {
      _ownerId = user?.id;
      final existing = widget.product;
      _productId = existing?.id;
      _titleController.text = existing?.title ?? '';
      _descriptionController.text = existing?.description ?? '';
      _cityController.text = existing?.city ?? user?.city ?? '';
      _priceController.text = existing?.priceFen == null
          ? ''
          : yuan(existing!.priceFen!);
      _categoryId = existing?.categoryId ?? 0;
      _tradeType = existing?.tradeType ?? 'online';
      _status = existing?.status ?? 'draft';
      _reviewReason = existing?.reviewReason ?? '';
      _existingImages = existing?.images ?? const [];
      _pendingImages.clear();
    } else if (_ownerId != user?.id) {
      _loadError = '账号已变更，请返回我的商品';
      return;
    }
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    if (_busy || _ownerId != context.auth.state.user?.id) return;
    final token = ++generation;
    setState(() => _loadError = null);
    try {
      final options = await repo.categories();
      if (current(token)) setState(() => _categories = options);
    } catch (error) {
      if (current(token)) setState(() => _loadError = failureMessage(error));
    }
  }

  Future<void> _run(Future<void> Function(int token) action) async {
    if (_busy || _status == 'pending' || !signedIn) return;
    final token = ++generation;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action(token);
    } catch (error) {
      if (current(token)) setState(() => _error = failureMessage(error));
    } finally {
      if (current(token)) setState(() => _busy = false);
    }
  }

  Future<void> _save(bool submit) async {
    if (_busy) return;
    _activeAction = submit ? 'submit' : 'save';
    try {
      await _run((token) async {
        final options = _categories;
        if (options == null) return;
        if (_categoryId <= 0 ||
            !options.any((option) => option.id == _categoryId)) {
          throw const ApiException('请选择启用中的商品分类');
        }
        final title = _titleController.text.trim();
        if (title.isEmpty) throw const ApiException('请填写商品标题');
        if (codePointLength(title) > 180) {
          throw const ApiException('商品标题需为 1–180 个字符');
        }
        if (!productTradeTypes.containsKey(_tradeType)) {
          throw const ApiException('请选择交易方式（线上沟通、线下交易、租赁协商或定制协商）');
        }
        final city = _cityController.text.trim();
        if (city.isEmpty) throw const ApiException('请填写城市');
        if (codePointLength(city) > 100) {
          throw const ApiException('城市需为 1–100 个字符');
        }
        final description = _descriptionController.text.trim();
        if (description.isEmpty) throw const ApiException('请填写商品描述');
        if (codePointLength(description) > 2000) {
          throw const ApiException('商品描述需为 1–2000 个字符');
        }
        final priceText = _priceController.text.trim();
        final price = priceFenFromInput(priceText);
        if (priceText.isNotEmpty && price == null) {
          throw const ApiException('价格应为 0–999999.99 元，最多两位小数，留空表示面议');
        }
        if (submit && _imageCount < 1) {
          throw const ApiException('请至少上传一张商品图片');
        }
        final input = ProductInput(
          categoryId: _categoryId,
          title: title,
          description: description,
          tradeType: _tradeType,
          city: city,
          priceFen: price,
        );
        final savedId = await repo.save(input, id: _productId);
        if (!current(token)) return;
        // 先记住服务端草稿 ID 与新状态：之后的重试走 PUT，不再重复创建。
        setState(() {
          _productId = savedId;
          _status = 'draft';
          _reviewReason = '';
        });
        while (_pendingImages.isNotEmpty) {
          final images = await repo.uploadImage(savedId, _pendingImages.first);
          if (!current(token)) return;
          setState(() {
            _existingImages = images;
            _pendingImages.removeAt(0);
          });
        }
        if (submit) {
          await repo.submit(savedId);
          if (mounted && current(token)) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('已提交审核，请等待管理员审核')));
            Navigator.of(context).pop();
          }
        } else {
          setState(() => _notice = '草稿已保存');
        }
      });
    } finally {
      _activeAction = null;
    }
  }

  Future<void> _deleteImage(int imageId) => _run((token) async {
    final id = _productId;
    if (id == null || id <= 0) return;
    final images = await repo.deleteImage(id, imageId);
    if (current(token)) {
      setState(() {
        _existingImages = images;
        _notice = '图片已删除';
      });
    }
  });

  void _addPending(Uint8List bytes) {
    if (!_imagesEditable) return;
    if (_imageCount >= maxProductImages) {
      setState(() => _error = '最多上传 5 张商品图片');
      return;
    }
    setState(() {
      _pendingImages.add(bytes);
      _error = null;
      _notice = null;
    });
  }

  void _removePending(Uint8List bytes) {
    if (!_imagesEditable) return;
    setState(() {
      _pendingImages.remove(bytes);
      _error = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final options = _categories;
    final title = _status == 'pending'
        ? '查看商品'
        : _productId == null
        ? '发布商品'
        : '编辑商品';
    return PopScope(
      canPop: !_busy,
      child: DetailScaffold(
        title: title,
        onRefresh: signedIn && !restoring ? _loadCategories : null,
        bottomBar: signedIn && options != null ? _buildBottomBar(scheme) : null,
        children: protectedBody(
          '登录后即可发布商品，无需创作者认证。',
          () => [
            if (_loadError != null)
              ErrorStateCard(
                title: '暂时无法编辑商品',
                message: _loadError!,
                onRetry: _loadCategories,
              )
            else if (options == null)
              const SkeletonList(count: 1)
            else
              ..._buildForm(scheme, options),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildForm(ColorScheme scheme, List<ProductCategory> options) {
    final editable = _formEditable;
    final imagesEditable = _imagesEditable;
    final categoryMissing =
        _categoryId != 0 && options.every((option) => option.id != _categoryId);
    return [
      if (_status == 'pending') ...[
        _Banner(
          text: '商品正在审核中，暂不可编辑、删除或提交审核。审核结束后可重新修改。',
          color: CoslinkColors.amber,
        ),
        const SizedBox(height: 10),
      ],
      if (_status == 'published') ...[
        const _Banner(text: '修改已发布商品将转为草稿，需重新提交审核。'),
        const SizedBox(height: 10),
      ],
      if (_reviewReason.trim().isNotEmpty) ...[
        _Banner(text: '审核/处理说明：${_reviewReason.trim()}', color: scheme.error),
        const SizedBox(height: 10),
      ],
      Text('商品标题', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      AppTextField(
        label: '商品标题（1–180 字）',
        controller: _titleController,
        enabled: editable,

        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      Text('商品分类', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      if (options.isEmpty)
        Text(
          '暂无启用中的商品分类，请稍后再试',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in options)
              FilterChip(
                label: Text(option.name),
                selected: _categoryId == option.id,
                onSelected: editable
                    ? (_) => setState(() => _categoryId = option.id)
                    : null,
              ),
          ],
        ),
      if (categoryMissing) ...[
        const SizedBox(height: 6),
        Text(
          '原商品分类已停用，请重新选择分类',
          style: TextStyle(color: scheme.error, fontSize: 12.5),
        ),
      ],
      const SizedBox(height: 16),
      Text('交易方式', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in productTradeTypes.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: _tradeType == entry.key,
              onSelected: editable
                  ? (_) => setState(() => _tradeType = entry.key)
                  : null,
            ),
        ],
      ),
      const SizedBox(height: 16),
      AppTextField(
        label: '价格（元，留空表示面议）',
        controller: _priceController,
        enabled: editable,

        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 6),
      Text(
        '最多两位小数，范围 0–999999.99 元；留空即「面议」。',
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
      ),
      const SizedBox(height: 14),
      AppTextField(
        label: '城市（1–100 字）',
        controller: _cityController,
        enabled: editable,

        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      Text('商品描述', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 8),
      AppTextField(
        label: '商品描述（1–2000 字）',
        controller: _descriptionController,
        enabled: editable,

        maxLines: 5,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerRight,
        child: Text(
          '${codePointLength(_descriptionController.text)} / 2000',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: Text('商品图片', style: _sectionTitleStyle(scheme))),
          Text(
            '$_imageCount / $maxProductImages',
            style: TextStyle(
              color: _imageCount >= maxProductImages
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        '第一张为封面，提交审核至少需要 1 张图片，最多 $maxProductImages 张。',
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      if (_status == 'published') ...[
        const SizedBox(height: 6),
        Text(
          '已发布商品不可直接修改图片；保存草稿转草稿后可重新编辑图片。',
          style: TextStyle(color: scheme.error, fontSize: 12, height: 1.45),
        ),
      ],
      if (_status == 'pending') ...[
        const SizedBox(height: 6),
        Text(
          '审核中不可修改图片。',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        ),
      ],
      const SizedBox(height: 10),
      if (_existingImages.isNotEmpty || _pendingImages.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final image in _existingImages)
              _ImageTile(
                label: '删除图片',
                onRemove: imagesEditable ? () => _deleteImage(image.id) : null,
                child: RemoteOrDataImage(source: image.image, height: 94),
              ),
            for (final bytes in _pendingImages)
              _ImageTile(
                label: '移除',
                onRemove: imagesEditable ? () => _removePending(bytes) : null,
                child: PhotoPreview(bytes, height: 94, width: 104),
              ),
          ],
        )
      else
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withAlpha(120),
            borderRadius: CoslinkRadius.mediaAll,
          ),
          child: Text(
            '还没有商品图片，点击下方「添加图片」上传',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ),
      if (imagesEditable) ...[
        const SizedBox(height: 10),
        PhotoPicker(
          label: '添加图片',
          enabled: imagesEditable && _imageCount < maxProductImages,
          onPicked: _addPending,
        ),
        if (_imageCount >= maxProductImages)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '最多上传 $maxProductImages 张商品图片，已达上限',
              style: TextStyle(color: scheme.primary, fontSize: 12),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          '新选图片会先保留在本地，保存草稿或提交审核时逐张上传；中途失败时已成功的不会重复上传。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        _status == 'pending'
            ? '审核中，暂不可编辑、删除或提交审核。'
            : '保存草稿后仍为草稿状态；提交审核后由管理员审核，通过后才会出现在商品市场。',
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.55,
        ),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _buildBottomBar(ColorScheme scheme) {
    final editable = _formEditable && !_busy;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outline)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: scheme.error,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _notice!,
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: LinearProgressIndicator(),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: editable ? () => _save(false) : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoslinkRadius.controlAll,
                      ),
                    ),
                    child: Text(
                      _busy && _activeAction == 'save' ? '保存中…' : '保存草稿',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: editable ? () => _save(true) : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoslinkRadius.controlAll,
                      ),
                    ),
                    child: Text(
                      _busy && _activeAction == 'submit' ? '提交中…' : '提交审核',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle _sectionTitleStyle(ColorScheme scheme) => TextStyle(
  color: scheme.onSurface,
  fontSize: 15.5,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.1,
);

class _Banner extends StatelessWidget {
  const _Banner({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = color ?? scheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tone.withAlpha(22),
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? scheme.onSurface,
          fontSize: 12.5,
          height: 1.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.child,
    required this.label,
    required this.onRemove,
  });

  final Widget child;
  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 104,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(CoslinkRadius.control),
            child: SizedBox(width: 104, height: 94, child: child),
          ),
          TextButton(
            onPressed: onRemove,
            style: TextButton.styleFrom(
              foregroundColor: scheme.error,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
