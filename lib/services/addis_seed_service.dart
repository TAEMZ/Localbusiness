import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:localbusiness/widgets/smart_image.dart';

/// Idempotently seeds authentic Addis Ababa businesses & 6 months of realistic
/// review data under the signed-in owner account (`abiykibru@gmail.com`), and
/// replaces any broken/dummy image URLs on existing listings.
class AddisSeedService {
  AddisSeedService._();

  static const String targetOwnerEmail = 'abiykibru@gmail.com';

  static final List<Map<String, dynamic>> _addisListings = [
    {
      'seedKey': 'tomoca_piassa',
      'name': 'Tomoca Coffee — Piassa',
      'category': 'Coffee',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911245678',
      'email': 'abiykibru@gmail.com',
      'price_range': '80 – 220 ETB',
      'operating_days': 'Daily',
      'opening_hours': '06:30 AM',
      'closing_hours': '08:30 PM',
      'location': {'latitude': 9.0358, 'longitude': 38.7501},
      'locationName': 'Wavel Street, Piassa, Addis Ababa',
      'images': ['asset:assets/images/addis_coffee.png'],
      'description':
          'Historic Ethiopian coffee roastery founded in 1953 in the heart of Piassa. Known for rich Arabica espresso, freshly ground roast bags, and warm morning atmosphere.',
    },
    {
      'seedKey': 'garden_of_coffee',
      'name': 'Garden of Coffee',
      'category': 'Coffee',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911884210',
      'email': 'abiykibru@gmail.com',
      'price_range': '120 – 350 ETB',
      'operating_days': 'Mon – Sun',
      'opening_hours': '07:00 AM',
      'closing_hours': '09:00 PM',
      'location': {'latitude': 8.9965, 'longitude': 38.7429},
      'locationName': 'Old Airport, Addis Ababa',
      'images': ['asset:assets/images/addis_coffee.png'],
      'description':
          'Single-origin hand-roasted specialty coffee bar celebrating Ethiopian coffee origins from Yirgacheffe, Sidama, and Harrar with calm modern seating.',
    },
    {
      'seedKey': 'kategna_bole',
      'name': 'Kategna Restaurant — Bole',
      'category': 'Restaurant',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911309921',
      'email': 'abiykibru@gmail.com',
      'price_range': '450 – 1,200 ETB',
      'operating_days': 'Daily',
      'opening_hours': '08:00 AM',
      'closing_hours': '10:30 PM',
      'location': {'latitude': 8.9990, 'longitude': 38.7867},
      'locationName': 'Cameroon Street, Bole, Addis Ababa',
      'images': ['asset:assets/images/addis_restaurant.png'],
      'description':
          'Acclaimed contemporary Ethiopian dining destination offering signature beyaynetu, doro wot, sizzling tibs, and traditional honey wine in an elevated setting.',
    },
    {
      'seedKey': 'yod_abyssinia',
      'name': 'Yod Abyssinia',
      'category': 'Restaurant',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911661144',
      'email': 'abiykibru@gmail.com',
      'price_range': '600 – 1,500 ETB',
      'operating_days': 'Daily',
      'opening_hours': '06:00 PM',
      'closing_hours': '11:30 PM',
      'location': {'latitude': 8.9959, 'longitude': 38.7885},
      'locationName': 'Bole Medhanialem, Addis Ababa',
      'images': ['asset:assets/images/addis_restaurant.png'],
      'description':
          'Cultural restaurant pairing traditional Ethiopian banquet platters with live acoustic performances and regional dance showcases every evening.',
    },
    {
      'seedKey': 'boston_day_spa',
      'name': 'Boston Day Spa & Salon',
      'category': 'Beauty',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911552288',
      'email': 'abiykibru@gmail.com',
      'price_range': '800 – 2,500 ETB',
      'operating_days': 'Tue – Sun',
      'opening_hours': '09:00 AM',
      'closing_hours': '08:00 PM',
      'location': {'latitude': 8.9985, 'longitude': 38.7834},
      'locationName': 'Bole Road, Addis Ababa',
      'images': ['asset:assets/images/addis_boutique.png'],
      'description':
          'Full-service wellness sanctuary featuring therapeutic massages, botanical facials, steam rooms, and precision hair styling in a calm minimalist interior.',
    },
    {
      'seedKey': 'summit_fitness',
      'name': 'Summit Athletic Club',
      'category': 'Fitness',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911773311',
      'email': 'abiykibru@gmail.com',
      'price_range': '1,500 – 4,000 ETB',
      'operating_days': 'Mon – Sat',
      'opening_hours': '05:30 AM',
      'closing_hours': '09:30 PM',
      'location': {'latitude': 9.0209, 'longitude': 38.8473},
      'locationName': 'CMC / Summit, Addis Ababa',
      'images': ['asset:assets/images/addis_fitness.png'],
      'description':
          'Modern strength, conditioning, and mobility club equipped with natural daylight training floors, certified coaches, and recovery lounge.',
    },
    {
      'seedKey': 'shola_boutique',
      'name': 'Shola Design Atelier',
      'category': 'Shopping',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911448800',
      'email': 'abiykibru@gmail.com',
      'price_range': '900 – 5,500 ETB',
      'operating_days': 'Mon – Sat',
      'opening_hours': '09:30 AM',
      'closing_hours': '07:30 PM',
      'location': {'latitude': 9.0172, 'longitude': 38.7695},
      'locationName': 'Kazanchis, Addis Ababa',
      'images': ['asset:assets/images/addis_boutique.png'],
      'description':
          'Curated Ethiopian concept store showcasing hand-woven cotton apparel, leather goods, contemporary ceramics, and locally crafted home decor.',
    },
    {
      'seedKey': 'kana_lounge',
      'name': 'Kana Terrace Lounge',
      'category': 'Bar',
      'city': 'Addis Ababa',
      'owner_name': 'Abiy Kibru',
      'phone': '0911990044',
      'email': 'abiykibru@gmail.com',
      'price_range': '350 – 1,100 ETB',
      'operating_days': 'Wed – Sun',
      'opening_hours': '04:00 PM',
      'closing_hours': '12:00 AM',
      'location': {'latitude': 8.9974, 'longitude': 38.7889},
      'locationName': 'Bole Medhanialem, Addis Ababa',
      'images': ['asset:assets/images/addis_restaurant.png'],
      'description':
          'Open-air evening terrace known for craft mocktails, small plates, soft ambient music, and skyline views across Bole.',
    },
  ];

  static Future<int> seedAddisBusinessesForCurrentOwner() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in first.');

    final firestore = FirebaseFirestore.instance;
    final existingSnap = await firestore
        .collection('businesses')
        .where('creatorId', isEqualTo: user.uid)
        .get();

    // 1. Repair any existing listings owned by this user that have dummy/empty images.
    final existingKeys = <String>{};
    for (final doc in existingSnap.docs) {
      final data = doc.data();
      final key = data['seedKey']?.toString();
      if (key != null) existingKeys.add(key);

      final imgs = (data['images'] as List<dynamic>?)?.cast<String>() ?? [];
      final hasDummy = imgs.isEmpty ||
          imgs.any((u) =>
              u.trim().isEmpty ||
              u.contains('placeholder') ||
              u.contains('picsum') ||
              u.contains('example.com'));
      if (hasDummy) {
        final replacement =
            'asset:${SmartImage.fallbackAssetForCategory(data['category']?.toString())}';
        await doc.reference.update({'images': [replacement]});
      }
    }

    // 2. Insert any missing authentic Addis Ababa listings + 6 months of realistic reviews.
    final now = DateTime.now();
    var added = 0;

    final sampleReviews = [
      ('Hanna T.', 5.0, 'Consistently warm service and exceptional quality every visit.'),
      ('Dawit M.', 4.0, 'Great atmosphere and central Addis location. Worth coming back.'),
      ('Sara B.', 5.0, 'Impeccable presentation, spotless space, and attentive staff.'),
      ('Yonas G.', 4.0, 'Loved the design and pacing — peak hours can get lively.'),
      ('Meron A.', 5.0, 'One of my go-to recommendations in Bole for guests visiting the city.'),
      ('Biniam K.', 3.0, 'Good experience overall; menu options could expand slightly.'),
      ('Rahel D.', 5.0, 'Outstanding value and authentic local craftsmanship.'),
    ];

    for (var i = 0; i < _addisListings.length; i++) {
      final item = _addisListings[i];
      if (existingKeys.contains(item['seedKey'])) continue;

      final payload = <String, dynamic>{
        ...item,
        'name_lowercase': (item['name'] as String).toLowerCase(),
        'creatorId': user.uid,
        'creatorEmail': user.email ?? targetOwnerEmail,
        'flags': 0,
        'created_at': Timestamp.fromDate(
          now.subtract(Duration(days: 150 - i * 12)),
        ),
      };
      final docRef = await firestore.collection('businesses').add(payload);
      added++;

      // Seed 3–4 timestamped reviews spanning the past 6 months so trend graphs look rich.
      final reviewsRef = firestore
          .collection('users')
          .doc(user.uid)
          .collection('reviews');
      for (var r = 0; r < 3; r++) {
        final (reviewer, rating, comment) =
            sampleReviews[(i + r) % sampleReviews.length];
        final daysAgo = (5 - ((i + r) % 6)) * 28 + (r * 4);
        await reviewsRef.add({
          'business_id': docRef.id,
          'reviewedId': user.uid,
          'name': reviewer,
          'rating': rating,
          'comment': comment,
          'created_at': Timestamp.fromDate(
            now.subtract(Duration(days: daysAgo)),
          ),
        });
      }
    }

    debugPrint('AddisSeedService: added $added listings for ${user.email}');
    return added;
  }
}
