import 'package:flutter/material.dart';

class CustomTextField extends StatelessWidget {
  final String hintText;
  final String? labelText;
  final TextEditingController controller;
  final bool isObscureText;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final InputDecoration? decoration;
  final TextStyle? textStyle;
  final bool isEmailField;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;

  const CustomTextField({
    super.key,
    required this.hintText,
    required this.controller,
    this.labelText,
    this.isObscureText = false,
    this.suffixIcon,
    this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.decoration,
    this.textStyle,
    this.isEmailField = false,
    this.onTap,
    this.onChanged,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      style: textStyle ?? Theme.of(context).textTheme.bodyLarge,
      decoration: decoration ??
          InputDecoration(
            labelText: labelText ?? hintText,
            hintText: hintText,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
          ),
      validator: validator ?? _defaultValidator,
      keyboardType: keyboardType ??
          (isEmailField ? TextInputType.emailAddress : TextInputType.text),
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: isObscureText,
      onTap: onTap,
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
    );
  }

  String? _defaultValidator(String? value) {
    if (value == null || value.isEmpty) {
      return "${labelText ?? hintText} is required.";
    }
    return null;
  }
}
