import 'package:flutter/material.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/views/user/search_results_page.dart';

class Search extends StatefulWidget {
  final TextEditingController searchController;
  final Function(String)? onCardClicked;

  const Search({
    super.key,
    required this.searchController,
    this.onCardClicked,
  });

  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  void _submit(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchResultsPage(query: trimmed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final localization = AppLocalizations.of(context)!;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.searchController,
      builder: (context, value, _) {
        return TextField(
          controller: widget.searchController,
          textInputAction: TextInputAction.search,
          onSubmitted: _submit,
          decoration: InputDecoration(
            hintText: localization.search,
            filled: true,
            fillColor: scheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: scheme.onSurfaceVariant,
            ),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () {
                      widget.searchController.clear();
                    },
                  )
                : IconButton(
                    tooltip: 'Search',
                    icon: Icon(
                      Icons.arrow_forward_rounded,
                      size: 19,
                      color: scheme.primary,
                    ),
                    onPressed: () => _submit(widget.searchController.text),
                  ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: scheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: scheme.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: scheme.primary, width: 1.5),
            ),
          ),
        );
      },
    );
  }
}
