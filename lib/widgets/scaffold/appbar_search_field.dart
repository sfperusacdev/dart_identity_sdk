import 'package:flutter/material.dart';

class AppBarSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onChanged;

  const AppBarSearchField({
    super.key,
    this.controller,
    this.hintText = 'Buscar...',
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final foreground = style.color ?? Theme.of(context).colorScheme.onSurface;

    return TextField(
      controller: controller,
      autofocus: true,
      onChanged: onChanged,
      style: style.copyWith(color: foreground),
      cursorColor: foreground,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: style.copyWith(color: foreground),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    );
  }
}
