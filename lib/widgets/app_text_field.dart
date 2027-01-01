// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_icon.dart';
import 'fit_text.dart';

/// A field for text, with its [label] above it.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.showLabel = true,
    this.hint,
    this.icon,
    this.error,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.obscure = false,
    this.isSecret = false,
    this.isAddress = false,
    this.maxLength,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    super.key,
  });

  /// A search field with [icon] and [hint] and no line above it.
  const AppTextField.search({
    required this.label,
    required this.controller,
    required String this.hint,
    this.focusNode,
    this.onChanged,
    super.key,
  }) : showLabel = false,
       icon = AppIcons.search,
       error = null,
       onSubmitted = null,
       autofocus = false,
       obscure = false,
       isSecret = false,
       isAddress = false,
       maxLength = null,
       maxLines = 1,
       keyboardType = null,
       inputFormatters = null,
       textInputAction = TextInputAction.search;

  final String label;

  /// False if only a screen reader needs the label.
  final bool showLabel;
  final TextEditingController controller;

  /// Grey text while the field is empty.
  final String? hint;
  final AppIcons? icon;

  /// What is wrong and what to do about it, below the field.
  final String? error;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool obscure;

  /// The keyboard neither learns nor corrects what is typed, and no other app is
  /// asked to fill it in or to store it.
  final bool isSecret;

  /// An address in the internet: the keyboard for it, which corrects nothing.
  final bool isAddress;
  final int? maxLength;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = this.icon;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
      borderSide: BorderSide(color: color, width: AppSizes.border),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        if (showLabel)
          ExcludeSemantics(child: Text(label, style: context.text.label)),
        MergeSemantics(
          child: Semantics(
            label: label,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              autofocus: autofocus,
              obscureText: obscure,
              enableSuggestions: !isSecret && !isAddress,
              autocorrect: isSecret || isAddress ? false : null,
              enableIMEPersonalizedLearning: !isSecret,
              // Null asks nobody; an empty list lets Android guess.
              autofillHints: isSecret ? null : const [],
              maxLines: maxLines,
              keyboardType: isSecret
                  ? TextInputType.visiblePassword
                  : isAddress
                  ? TextInputType.url
                  : keyboardType,
              inputFormatters: [
                if (maxLength != null)
                  LengthLimitingTextInputFormatter(maxLength),
                ...?inputFormatters,
              ],
              textInputAction: textInputAction,
              style: context.text.field,
              decoration: InputDecoration(
                // An address has no place to break.
                hint: switch (hint) {
                  final hint? when isAddress => FitText(
                    hint,
                    style: context.text.field.copyWith(color: colors.muted),
                  ),
                  _ => null,
                },
                hintText: isAddress ? null : hint,
                hintStyle: context.text.field.copyWith(color: colors.muted),
                hintMaxLines: 3,
                errorText: error,
                errorStyle: context.text.sub.copyWith(color: colors.warning),
                // German with the largest text on a phone 320 wide needs 7.
                errorMaxLines: 10,
                isDense: true,
                constraints: const BoxConstraints(minHeight: 54),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                prefixIcon: icon == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(left: 14, right: 12),
                        child: AppIcon(icon, color: colors.muted),
                      ),
                prefixIconConstraints: const BoxConstraints(),
                enabledBorder: border(colors.line),
                focusedBorder: border(colors.accent),
                errorBorder: border(colors.warning),
                focusedErrorBorder: border(colors.warning),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
