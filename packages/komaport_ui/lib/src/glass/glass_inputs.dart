// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Clean iOS 26/27 rounded capsule search field using a subtle monochrome fill
/// and hairline border (never stacks glass-on-glass inside modal sheets).
final class GlassSearchBar extends StatefulWidget {
  const GlassSearchBar({
    this.controller,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.useOwnLayer = false,
    super.key,
  });

  final TextEditingController? controller;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool useOwnLayer;

  @override
  State<GlassSearchBar> createState() => _GlassSearchBarState();
}

final class _GlassSearchBarState extends State<GlassSearchBar> {
  TextEditingController? _internalController;
  final FocusNode _focusNode = FocusNode();
  bool _hasText = false;
  bool _isFocused = false;

  TextEditingController get _controller => widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_handleTextChanged);
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant GlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _internalController)?.removeListener(_handleTextChanged);
      _controller.addListener(_handleTextChanged);
      _hasText = _controller.text.isNotEmpty;
    }
  }

  void _handleTextChanged() {
    final bool hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText && mounted) {
      setState(() => _hasText = hasText);
    }
  }

  void _handleFocusChanged() {
    if (_focusNode.hasFocus != _isFocused && mounted) {
      setState(() => _isFocused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTextChanged);
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0x18FFFFFF) : const Color(0x0E000000);
    final Color borderColor = _isFocused
        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.7)
        : (isDark ? const Color(0x22FFFFFF) : const Color(0x16000000));
    final textColor = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);
    final placeholderColor = isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);
    final iconColor = isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);

    return Container(
      height: 40,
      decoration: ShapeDecoration(
        color: fill,
        shape: LiquidRoundedSuperellipse(
          borderRadius: 20,
          side: BorderSide(color: borderColor, width: _isFocused ? 1.0 : 0.75),
        ),
      ),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Icon(CupertinoIcons.search, size: 17, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: CupertinoTextField(
              controller: _controller,
              focusNode: _focusNode,
              placeholder: widget.placeholder,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              decoration: const BoxDecoration(),
              padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
              style: TextStyle(fontSize: 15, color: textColor, letterSpacing: -0.15),
              placeholderStyle: TextStyle(fontSize: 15, color: placeholderColor, letterSpacing: -0.15),
              cursorColor: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (_hasText) ...<Widget>[
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: 'Clear',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _controller.clear();
                  widget.onChanged?.call('');
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(2),
                  child: Icon(CupertinoIcons.clear_circled_solid, size: 16, color: iconColor),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Clean iOS 26/27 rounded text input field with monochrome fill, hairline
/// border, and accent focus outline.
final class GlassTextField extends StatefulWidget {
  const GlassTextField({
    this.controller,
    this.placeholder,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.useOwnLayer = false,
    this.obscureText = false,
    super.key,
  });

  final TextEditingController? controller;
  final String? placeholder;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool useOwnLayer;
  final bool obscureText;

  @override
  State<GlassTextField> createState() => _GlassTextFieldState();
}

final class _GlassTextFieldState extends State<GlassTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChanged);
  }

  void _handleFocusChanged() {
    if (_focusNode.hasFocus != _isFocused && mounted) {
      setState(() => _isFocused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? const Color(0x18FFFFFF) : const Color(0x0E000000);
    final Color borderColor = _isFocused
        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.78)
        : (isDark ? const Color(0x22FFFFFF) : const Color(0x16000000));
    final textColor = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);
    final placeholderColor = isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);

    return Container(
      height: 44,
      decoration: ShapeDecoration(
        color: fill,
        shape: LiquidRoundedSuperellipse(
          borderRadius: 14,
          side: BorderSide(color: borderColor, width: _isFocused ? 1.0 : 0.75),
        ),
      ),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
      alignment: AlignmentDirectional.center,
      child: CupertinoTextField(
        controller: widget.controller,
        focusNode: _focusNode,
        placeholder: widget.placeholder,
        keyboardType: widget.keyboardType,
        obscureText: widget.obscureText,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        decoration: const BoxDecoration(),
        padding: const EdgeInsetsDirectional.symmetric(vertical: 10),
        style: TextStyle(fontSize: 15, color: textColor, letterSpacing: -0.15),
        placeholderStyle: TextStyle(fontSize: 15, color: placeholderColor, letterSpacing: -0.15),
        cursorColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
