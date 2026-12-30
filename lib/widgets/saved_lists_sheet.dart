import 'package:flutter/material.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// Sheet for adding/removing a business across personal custom Saved Lists,
/// creating new folders, and sharing a clean summary of any list.
class SavedListsSheet extends StatefulWidget {
  final String? businessId;
  final String? businessName;

  const SavedListsSheet({super.key, this.businessId, this.businessName});

  static Future<void> show(
    BuildContext context, {
    String? businessId,
    String? businessName,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => SavedListsSheet(
        businessId: businessId,
        businessName: businessName,
      ),
    );
  }

  @override
  State<SavedListsSheet> createState() => _SavedListsSheetState();
}

class _SavedListsSheetState extends State<SavedListsSheet> {
  final _nameCtrl = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createList(BusinessProvider provider) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Sonner.warning(context, 'Enter a list name first.');
      return;
    }
    setState(() => _creating = true);
    final ok = await provider.createSavedList(
      name,
      initialBusinessId: widget.businessId,
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (ok) {
      _nameCtrl.clear();
      Sonner.success(context, 'List created', description: name);
    } else {
      Sonner.error(context, 'Sign in to create saved lists.');
    }
  }

  void _shareList(
    BuildContext context,
    Map<String, dynamic> list,
    BusinessProvider provider,
  ) {
    final name = (list['name'] ?? 'Saved List').toString();
    final ids = ((list['businessIds'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final lines = <String>['$name (Addis Guide)', ''];
    for (final id in ids) {
      final b = provider.businessById(id);
      if (b == null) continue;
      final bName = (b['name'] ?? 'Business').toString();
      final city = (b['city'] ?? '').toString();
      lines.add(city.isNotEmpty ? '- $bName ($city)' : '- $bName');
    }
    if (lines.length == 2) {
      Sonner.warning(context, 'Add at least one place before sharing.');
      return;
    }
    Share.share(lines.join('\n'), subject: name);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final l = AppLocalizations.of(context)!;
    final provider = Provider.of<BusinessProvider>(context);
    final lists = provider.savedLists;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        22 + (bottomInset > sysBottom ? bottomInset : sysBottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 3.5,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            widget.businessId != null ? l.add_to_list : l.saved_lists,
            style: AppTypography.display(context, size: 22),
          ),
          if (widget.businessName != null) ...[
            const SizedBox(height: 4),
            Text(
              widget.businessName!,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l.new_list,
                    hintText: 'e.g. Bole Coffee, Weekend Dinner',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _creating ? null : () => _createList(provider),
                  child: Text(_creating ? '...' : l.create_list),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: scheme.outline),
          if (lists.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                l.no_lists_yet,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Column(
              children: List.generate(lists.length, (i) {
                final list = lists[i];
                final listId = (list['id'] ?? '').toString();
                final name = (list['name'] ?? 'List').toString();
                final ids = ((list['businessIds'] as List<dynamic>?) ?? const [])
                    .map((e) => e.toString())
                    .toSet();
                final contains = widget.businessId != null &&
                    ids.contains(widget.businessId);

                return Column(
                  children: [
                    InkWell(
                      onTap: widget.businessId != null
                          ? () => provider.toggleBusinessInList(
                                listId,
                                widget.businessId!,
                              )
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Icon(
                              widget.businessId != null
                                  ? (contains
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined)
                                  : Icons.folder_outlined,
                              size: 20,
                              color: contains ? accent : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${ids.length} ${ids.length == 1 ? 'place' : 'places'}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l.share_list,
                              icon: Icon(
                                Icons.ios_share_rounded,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  _shareList(context, list, provider),
                            ),
                            IconButton(
                              tooltip: l.delete,
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                              onPressed: () async {
                                final ok = await Sonner.confirm(
                                  context,
                                  title: 'Delete "$name"?',
                                  message:
                                      'Places inside stay in your directory.',
                                  confirmLabel: l.delete,
                                  isDestructive: true,
                                );
                                if (ok) {
                                  await provider.deleteSavedList(listId);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (i < lists.length - 1)
                      Divider(height: 1, color: scheme.outline),
                  ],
                );
              }),
            ),
        ],
      ),
    );
  }
}
