import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import 'state_views.dart';

/// 全屏详情页的统一骨架：返回按钮 + 居中标题 + 可滚动内容（默认支持下拉刷新）。
/// 独立路由会覆盖主壳底栏，因此无需额外隐藏逻辑。
class DetailScaffold extends StatelessWidget {
  const DetailScaffold({
    super.key,
    required this.title,
    required this.children,
    this.onRefresh,
    this.actions,
    this.bottomBar,
  });

  final String title;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final List<Widget>? actions;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
      children: children,
    );
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 62,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, size: 21),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surface,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outline),
            ),
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: actions,
      ),
      body: SafeArea(
        top: false,
        child: onRefresh == null
            ? list
            : RefreshIndicator(
                color: scheme.primary,
                backgroundColor: scheme.surface,
                onRefresh: onRefresh!,
                child: list,
              ),
      ),
      bottomNavigationBar: bottomBar,
    );
  }
}

/// 主壳 Tab 页的统一骨架：顶部标题 + 可滚动内容 + 底部为悬浮底栏预留的 126 内边距。
class CoslinkPage extends StatelessWidget {
  const CoslinkPage({
    super.key,
    required this.title,
    this.subtitle = '',
    this.trailing,
    required this.children,
    this.onRefresh,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
      children: [
        PageHeading(title: title, subtitle: subtitle, trailing: trailing),
        ...children,
      ],
    );
    return SafeArea(
      bottom: false,
      child: onRefresh == null
          ? list
          : RefreshIndicator(
              color: scheme.primary,
              backgroundColor: scheme.surface,
              onRefresh: onRefresh!,
              child: list,
            ),
    );
  }
}

/// 深绿色品牌 Hero 卡片容器（亮/暗主题通用）。
class BrandHeroCard extends StatelessWidget {
  const BrandHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF173F37)],
        ),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(34),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFFF1F8ED)),
        child: child,
      ),
    );
  }
}

/// 表单输入框：统一圆角、标签、禁用与字数上限（超出上限的输入会被截断）。
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.enabled = true,
    this.maxLength,
    this.maxLines = 1,
    this.keyboardType,
    this.onChanged,
    this.hintText,
    this.obscureText = false,
    this.textInputAction,
  });

  final String label;
  final TextEditingController? controller;
  final bool enabled;
  final int? maxLength;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final String? hintText;
  final bool obscureText;
  final TextInputAction? textInputAction;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late final bool _owns = widget.controller == null;

  @override
  void dispose() {
    if (_owns) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxLength = widget.maxLength;
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      maxLines: widget.maxLines,
      minLines: widget.maxLines > 1 ? widget.maxLines : 1,
      keyboardType: widget.keyboardType,
      obscureText: widget.obscureText,
      textInputAction: widget.textInputAction,
      maxLength: maxLength,
      buildCounter: (
        _, {
        required currentLength,
        required isFocused,
        required maxLength,
      }) => null,
      onChanged: (value) {
        if (maxLength != null && value.length > maxLength) {
          final trimmed = value.substring(0, maxLength);
          _controller.value = TextEditingValue(
            text: trimmed,
            selection: TextSelection.collapsed(offset: trimmed.length),
          );
          widget.onChanged?.call(trimmed);
          return;
        }
        widget.onChanged?.call(value);
      },
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText,
        alignLabelWithHint: widget.maxLines > 1,
      ),
    );
  }
}
