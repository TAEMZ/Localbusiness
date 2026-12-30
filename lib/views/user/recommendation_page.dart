import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:localbusiness/l10n/app_localizations.dart';
import '/consts.dart';
import 'details_page.dart';

class RecommendationPage extends StatefulWidget {
  final Function(String)? onCardClicked;
  final TextEditingController searchController;

  const RecommendationPage({
    super.key,
    this.onCardClicked,
    required this.searchController,
  });

  @override
  State<RecommendationPage> createState() => _RecommendationPageState();
}

class _RecommendationPageState extends State<RecommendationPage> {
  final TextEditingController _queryController = TextEditingController();
  List<Map<String, dynamic>> _recommendations = [];
  bool _isLoading = false;
  String _message = '';

  static const _quickPrompts = [
    'Quiet cafe to work',
    'Best dinner spot nearby',
    'Gym or fitness studio',
    'Clothing & shopping',
  ];

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _fetchRecommendations([String? preset]) async {
    final userInput = (preset ?? _queryController.text).trim();
    if (preset != null) _queryController.text = preset;

    if (userInput.isEmpty) {
      setState(() => _message = 'Enter what you are looking for.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _recommendations = [];
      _message = '';
    });

    try {
      final businessesSnapshot =
          await FirebaseFirestore.instance.collection('businesses').get();
      final businesses = businessesSnapshot.docs
          .map((doc) => {'id': doc.id, ...doc.data()})
          .toList();

      if (businesses.isEmpty) {
        if (!mounted) return;
        setState(() => _message = 'No businesses listed yet.');
        return;
      }

      final prompt = '''
The user is looking for: "$userInput".
Interpret the user's intent and recommend up to 5 best matching businesses.

Available businesses:
${businesses.map((b) => "${b['name']} - ${b['category']} in ${b['city']}. ${b['description']}").join("\n")}

Return ONLY a valid JSON array of up to 5 objects with keys: name, category, city, description.
''';

      final response = await http.post(
        Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$GEMINI_API_KEY',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ]
        }),
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        var rawText =
            (jsonResponse['candidates']?[0]?['content']?['parts']?[0]?['text'] ??
                    '')
                .toString()
                .trim();
        rawText = rawText.replaceAll('```json', '').replaceAll('```', '').trim();
        final aiResults = jsonDecode(rawText) as List<dynamic>;
        final matched = businesses
            .where((b) => aiResults.any((ai) => ai['name'] == b['name']))
            .toList();
        setState(() {
          _recommendations = matched;
          if (matched.isEmpty) {
            _message = 'No close matches found for "$userInput".';
          }
        });
      } else {
        setState(() => _message = 'Unable to get recommendations right now.');
      }
    } catch (e) {
      debugPrint('Recommendation error: $e');
      if (!mounted) return;
      setState(() => _message = 'Unable to process recommendations right now.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _recommendFromFavorites() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _message = 'Sign in to get personalized suggestions.');
      return;
    }

    setState(() {
      _isLoading = true;
      _recommendations = [];
      _message = '';
    });

    try {
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);
      final results = await Future.wait([
        userRef.collection('favorites').get(),
        userRef.collection('bookmarks').get(),
      ]);

      final savedIds = {
        ...results[0].docs.map((d) => d.id),
        ...results[1].docs.map((d) => d.id),
      }.take(30).toList();

      if (savedIds.isEmpty) {
        if (!mounted) return;
        setState(
          () => _message = 'Save a few favorites or bookmarks first.',
        );
        return;
      }

      final businessesSnapshot = await FirebaseFirestore.instance
          .collection('businesses')
          .where(FieldPath.documentId, whereIn: savedIds)
          .get();

      if (businessesSnapshot.docs.isEmpty) {
        if (!mounted) return;
        setState(() => _message = 'No similar businesses found.');
        return;
      }

      final category =
          businessesSnapshot.docs.first.data()['category']?.toString();
      if (category == null) {
        if (!mounted) return;
        setState(() => _message = 'No similar businesses found.');
        return;
      }

      final similar = await FirebaseFirestore.instance
          .collection('businesses')
          .where('category', isEqualTo: category)
          .limit(10)
          .get();

      if (!mounted) return;
      setState(() {
        _recommendations =
            similar.docs.map((d) => {'id': d.id, ...d.data()}).toList();
      });
    } catch (e) {
      debugPrint('Error in _recommendFromFavorites: $e');
      if (!mounted) return;
      setState(() => _message = 'Unable to load personalized suggestions.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(localization.find_businesses),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          32 + MediaQuery.of(context).viewPadding.bottom,
        ),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_outlined,
                          size: 20, color: scheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Assistant Search',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _queryController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _fetchRecommendations(),
                    decoration: InputDecoration(
                      hintText: localization.what_are_you_looking,
                      suffixIcon: IconButton(
                        tooltip: 'Search',
                        icon: Icon(Icons.arrow_forward_rounded,
                            color: scheme.primary),
                        onPressed: _isLoading ? null : _fetchRecommendations,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickPrompts
                        .map(
                          (prompt) => ActionChip(
                            label: Text(
                              prompt,
                              style: textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            side: BorderSide(color: scheme.outline),
                            backgroundColor: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.6),
                            onPressed: _isLoading
                                ? null
                                : () => _fetchRecommendations(prompt),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _recommendFromFavorites,
                      icon: const Icon(Icons.favorite_outline_rounded, size: 18),
                      label: Text(localization.recommend),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: CircularProgressIndicator(color: scheme.primary),
              ),
            ),

          if (_message.isNotEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _message,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),

          ..._recommendations.map((business) {
            final name = (business['name'] ?? 'Business').toString();
            final category = (business['category'] ?? 'General').toString();
            final city = (business['city'] ?? '').toString();
            final description = (business['description'] ?? '').toString();
            final id = (business['id'] ?? '').toString();
            final creatorId = (business['creatorId'] ?? '').toString();

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                key: ValueKey('rec-$id'),
                margin: EdgeInsets.zero,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (id.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(
                            businessId: id,
                            creatorId: creatorId,
                          ),
                        ),
                      );
                    } else {
                      widget.onCardClicked?.call(name);
                      widget.searchController.text = name;
                      Navigator.pop(context);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          city.isNotEmpty ? '$category · $city' : category,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
