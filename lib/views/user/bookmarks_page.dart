import 'package:flutter/material.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:provider/provider.dart';
import 'user_business_card.dart';

class BookmarksPage extends StatelessWidget {
  const BookmarksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final provider = Provider.of<BusinessProvider>(context);
    final bookmarks = provider.bookmarkedBusinesses;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: () => provider.ensureLoaded(forceRefresh: true),
      child: bookmarks.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 80),
                Center(
                  child: Icon(
                    Icons.bookmark_outline_rounded,
                    size: 48,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No bookmarks yet',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bookmark businesses you want to visit or contact later.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: bookmarks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (_, index) {
                final business = bookmarks[index];
                return UserBusinessCard(
                  key: ValueKey('bm-${business['id']}'),
                  businessData: business,
                  removeLabel: 'Remove',
                  onRemove: () => provider.toggleBookmark(business),
                );
              },
            ),
    );
  }
}
