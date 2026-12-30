import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_am.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('am'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('nl')
  ];

  /// No description provided for @app_title.
  ///
  /// In en, this message translates to:
  /// **'Addis Guide'**
  String get app_title;

  /// No description provided for @drawer_toggle_theme.
  ///
  /// In en, this message translates to:
  /// **'Toggle Theme'**
  String get drawer_toggle_theme;

  /// No description provided for @drawer_language.
  ///
  /// In en, this message translates to:
  /// **'Change Language'**
  String get drawer_language;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @discover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discover;

  /// No description provided for @listings.
  ///
  /// In en, this message translates to:
  /// **'Listings'**
  String get listings;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarks;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get review;

  /// No description provided for @business_details.
  ///
  /// In en, this message translates to:
  /// **'Business Details'**
  String get business_details;

  /// No description provided for @discover_businesses.
  ///
  /// In en, this message translates to:
  /// **'Discover Businesses'**
  String get discover_businesses;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @user_reviews.
  ///
  /// In en, this message translates to:
  /// **'User Reviews'**
  String get user_reviews;

  /// No description provided for @near_you.
  ///
  /// In en, this message translates to:
  /// **'Near You'**
  String get near_you;

  /// No description provided for @nearest.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get nearest;

  /// No description provided for @fetch_business_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch the business owner'**
  String get fetch_business_error;

  /// No description provided for @review_updated.
  ///
  /// In en, this message translates to:
  /// **'Review updated successfully'**
  String get review_updated;

  /// No description provided for @review_submitted.
  ///
  /// In en, this message translates to:
  /// **'Review submitted successfully'**
  String get review_submitted;

  /// No description provided for @error_saving_review.
  ///
  /// In en, this message translates to:
  /// **'Error saving the review'**
  String get error_saving_review;

  /// No description provided for @edit_review.
  ///
  /// In en, this message translates to:
  /// **'Edit Your Review'**
  String get edit_review;

  /// No description provided for @write_review.
  ///
  /// In en, this message translates to:
  /// **'Write Your Review'**
  String get write_review;

  /// No description provided for @your_review.
  ///
  /// In en, this message translates to:
  /// **'Your Review'**
  String get your_review;

  /// No description provided for @your_name.
  ///
  /// In en, this message translates to:
  /// **'Your Name'**
  String get your_name;

  /// No description provided for @rating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rating;

  /// No description provided for @comments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get comments;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @no_reviews.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get no_reviews;

  /// No description provided for @no_comment.
  ///
  /// In en, this message translates to:
  /// **'No comment'**
  String get no_comment;

  /// No description provided for @no_business.
  ///
  /// In en, this message translates to:
  /// **'No business found'**
  String get no_business;

  /// No description provided for @my_reviews.
  ///
  /// In en, this message translates to:
  /// **'My Reviews'**
  String get my_reviews;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get unknown;

  /// No description provided for @no_nearby_businesses.
  ///
  /// In en, this message translates to:
  /// **'No nearby businesses found'**
  String get no_nearby_businesses;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @error_business.
  ///
  /// In en, this message translates to:
  /// **'Failed to retrieve businesses'**
  String get error_business;

  /// No description provided for @location_Prompt.
  ///
  /// In en, this message translates to:
  /// **'Enable location to find businesses nearby'**
  String get location_Prompt;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search for businesses'**
  String get search;

  /// No description provided for @search_result.
  ///
  /// In en, this message translates to:
  /// **'You searched for'**
  String get search_result;

  /// No description provided for @business_deleted.
  ///
  /// In en, this message translates to:
  /// **'Business deleted successfully'**
  String get business_deleted;

  /// No description provided for @delete_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete business: {error}'**
  String delete_error(Object error);

  /// No description provided for @business_updated.
  ///
  /// In en, this message translates to:
  /// **'Business updated successfully'**
  String get business_updated;

  /// No description provided for @update_error.
  ///
  /// In en, this message translates to:
  /// **'Failed to update business: {error}'**
  String update_error(Object error);

  /// No description provided for @add_business.
  ///
  /// In en, this message translates to:
  /// **'Add Business'**
  String get add_business;

  /// No description provided for @business_name.
  ///
  /// In en, this message translates to:
  /// **'Business Name'**
  String get business_name;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phone;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @catagory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get catagory;

  /// No description provided for @image.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get image;

  /// No description provided for @opening_hrs.
  ///
  /// In en, this message translates to:
  /// **'Opening Hours'**
  String get opening_hrs;

  /// No description provided for @closing_hrs.
  ///
  /// In en, this message translates to:
  /// **'Closing Hours'**
  String get closing_hrs;

  /// No description provided for @pick_location.
  ///
  /// In en, this message translates to:
  /// **'Pick a Location'**
  String get pick_location;

  /// No description provided for @analytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analytics;

  /// No description provided for @your_analytics.
  ///
  /// In en, this message translates to:
  /// **'Your Analytics'**
  String get your_analytics;

  /// No description provided for @total_rating.
  ///
  /// In en, this message translates to:
  /// **'Average Rating'**
  String get total_rating;

  /// No description provided for @total_reviews.
  ///
  /// In en, this message translates to:
  /// **'Total Reviews'**
  String get total_reviews;

  /// No description provided for @total_positive.
  ///
  /// In en, this message translates to:
  /// **'Positive Ratings'**
  String get total_positive;

  /// No description provided for @total_negative.
  ///
  /// In en, this message translates to:
  /// **'Negative Reviews'**
  String get total_negative;

  /// No description provided for @total_businesses.
  ///
  /// In en, this message translates to:
  /// **'Total Businesses'**
  String get total_businesses;

  /// No description provided for @total_flags.
  ///
  /// In en, this message translates to:
  /// **'Total Flags'**
  String get total_flags;

  /// No description provided for @businesses.
  ///
  /// In en, this message translates to:
  /// **'Businesses'**
  String get businesses;

  /// No description provided for @owner_dashboard.
  ///
  /// In en, this message translates to:
  /// **'Owner Dashboard'**
  String get owner_dashboard;

  /// No description provided for @delivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get delivery;

  /// No description provided for @restaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get restaurant;

  /// No description provided for @coffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get coffee;

  /// No description provided for @hairdresser.
  ///
  /// In en, this message translates to:
  /// **'Hairdresser'**
  String get hairdresser;

  /// No description provided for @bar.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get bar;

  /// No description provided for @flag_business.
  ///
  /// In en, this message translates to:
  /// **'Report Business'**
  String get flag_business;

  /// No description provided for @flag_business_confirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to report this business?'**
  String get flag_business_confirmation;

  /// No description provided for @business_flagged.
  ///
  /// In en, this message translates to:
  /// **'Business reported for review'**
  String get business_flagged;

  /// No description provided for @flag.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get flag;

  /// No description provided for @flag_review.
  ///
  /// In en, this message translates to:
  /// **'Report Review'**
  String get flag_review;

  /// No description provided for @flag_review_confirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to report this review?'**
  String get flag_review_confirmation;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @flagged.
  ///
  /// In en, this message translates to:
  /// **'Reported'**
  String get flagged;

  /// No description provided for @five_star.
  ///
  /// In en, this message translates to:
  /// **'5 Star Ratings'**
  String get five_star;

  /// No description provided for @shopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shopping;

  /// No description provided for @entertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get entertainment;

  /// No description provided for @beauty.
  ///
  /// In en, this message translates to:
  /// **'Beauty'**
  String get beauty;

  /// No description provided for @health.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get health;

  /// No description provided for @fitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get fitness;

  /// No description provided for @reviewer.
  ///
  /// In en, this message translates to:
  /// **'Reviewer'**
  String get reviewer;

  /// No description provided for @owners_name.
  ///
  /// In en, this message translates to:
  /// **'Business Owner\'s Name'**
  String get owners_name;

  /// No description provided for @operating_days.
  ///
  /// In en, this message translates to:
  /// **'Operating Days (e.g. Mon-Fri)'**
  String get operating_days;

  /// No description provided for @prince_range.
  ///
  /// In en, this message translates to:
  /// **'Price Range (e.g. 200-800 ETB)'**
  String get prince_range;

  /// No description provided for @failed_to_delete_business.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete business'**
  String get failed_to_delete_business;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @are_you_sure_you_want_to_delete_business.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this listing?'**
  String get are_you_sure_you_want_to_delete_business;

  /// No description provided for @delete_business_title.
  ///
  /// In en, this message translates to:
  /// **'Delete Business'**
  String get delete_business_title;

  /// No description provided for @manage_your_business.
  ///
  /// In en, this message translates to:
  /// **'Manage your Businesses'**
  String get manage_your_business;

  /// No description provided for @continue_as_guest.
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get continue_as_guest;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @sign_up.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get sign_up;

  /// No description provided for @or_continue_with.
  ///
  /// In en, this message translates to:
  /// **'Or continue with'**
  String get or_continue_with;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @others.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get others;

  /// No description provided for @fetching_Directions.
  ///
  /// In en, this message translates to:
  /// **'Fetching Directions...'**
  String get fetching_Directions;

  /// No description provided for @get_directions.
  ///
  /// In en, this message translates to:
  /// **'Get Directions'**
  String get get_directions;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @find_businesses.
  ///
  /// In en, this message translates to:
  /// **'Find Businesses'**
  String get find_businesses;

  /// No description provided for @what_are_you_looking.
  ///
  /// In en, this message translates to:
  /// **'What are you looking for?'**
  String get what_are_you_looking;

  /// No description provided for @recommend.
  ///
  /// In en, this message translates to:
  /// **'Recommend Based on My Activity'**
  String get recommend;

  /// No description provided for @enable_location.
  ///
  /// In en, this message translates to:
  /// **'Enable Location'**
  String get enable_location;

  /// No description provided for @enable_notification.
  ///
  /// In en, this message translates to:
  /// **'Enable Notifications'**
  String get enable_notification;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @terms_of_service.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get terms_of_service;

  /// No description provided for @credits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get credits;

  /// No description provided for @all_categories.
  ///
  /// In en, this message translates to:
  /// **'All Categories'**
  String get all_categories;

  /// No description provided for @offers.
  ///
  /// In en, this message translates to:
  /// **'Offers'**
  String get offers;

  /// No description provided for @new_offer.
  ///
  /// In en, this message translates to:
  /// **'New Offer'**
  String get new_offer;

  /// No description provided for @active_offers.
  ///
  /// In en, this message translates to:
  /// **'Active Offers'**
  String get active_offers;

  /// No description provided for @trending_now.
  ///
  /// In en, this message translates to:
  /// **'Trending Now'**
  String get trending_now;

  /// No description provided for @see_all.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get see_all;

  /// No description provided for @open_now.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get open_now;

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @temporarily_closed.
  ///
  /// In en, this message translates to:
  /// **'Temporarily Closed'**
  String get temporarily_closed;

  /// No description provided for @fasting_menu.
  ///
  /// In en, this message translates to:
  /// **'Fasting Menu (Tsom)'**
  String get fasting_menu;

  /// No description provided for @holiday_hours.
  ///
  /// In en, this message translates to:
  /// **'Special / Holiday Hours'**
  String get holiday_hours;

  /// No description provided for @quick_status.
  ///
  /// In en, this message translates to:
  /// **'Quick Status'**
  String get quick_status;

  /// No description provided for @payment_methods.
  ///
  /// In en, this message translates to:
  /// **'Payment Methods'**
  String get payment_methods;

  /// No description provided for @amenities.
  ///
  /// In en, this message translates to:
  /// **'Amenities'**
  String get amenities;

  /// No description provided for @menu_prices.
  ///
  /// In en, this message translates to:
  /// **'Menu & Prices'**
  String get menu_prices;

  /// No description provided for @landmark.
  ///
  /// In en, this message translates to:
  /// **'Landmark'**
  String get landmark;

  /// No description provided for @verified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verified;

  /// No description provided for @get_verified.
  ///
  /// In en, this message translates to:
  /// **'Get Verified'**
  String get get_verified;

  /// No description provided for @follow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get follow;

  /// No description provided for @following.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get following;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @qr_card.
  ///
  /// In en, this message translates to:
  /// **'QR Card'**
  String get qr_card;

  /// No description provided for @list_view.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get list_view;

  /// No description provided for @map_view.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map_view;

  /// No description provided for @claim_offer.
  ///
  /// In en, this message translates to:
  /// **'Claim Code'**
  String get claim_offer;

  /// No description provided for @claimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get claimed;

  /// No description provided for @redeemed.
  ///
  /// In en, this message translates to:
  /// **'Redeemed'**
  String get redeemed;

  /// No description provided for @saved_lists.
  ///
  /// In en, this message translates to:
  /// **'Saved Lists'**
  String get saved_lists;

  /// No description provided for @new_list.
  ///
  /// In en, this message translates to:
  /// **'New List'**
  String get new_list;

  /// No description provided for @list_name.
  ///
  /// In en, this message translates to:
  /// **'List Name'**
  String get list_name;

  /// No description provided for @add_to_list.
  ///
  /// In en, this message translates to:
  /// **'Add to List'**
  String get add_to_list;

  /// No description provided for @share_list.
  ///
  /// In en, this message translates to:
  /// **'Share List'**
  String get share_list;

  /// No description provided for @no_lists_yet.
  ///
  /// In en, this message translates to:
  /// **'No custom lists yet'**
  String get no_lists_yet;

  /// No description provided for @create_list.
  ///
  /// In en, this message translates to:
  /// **'Create List'**
  String get create_list;

  /// No description provided for @helpful.
  ///
  /// In en, this message translates to:
  /// **'Helpful'**
  String get helpful;

  /// No description provided for @pinned_review.
  ///
  /// In en, this message translates to:
  /// **'Pinned Review'**
  String get pinned_review;

  /// No description provided for @pin_review.
  ///
  /// In en, this message translates to:
  /// **'Pin Review'**
  String get pin_review;

  /// No description provided for @unpin_review.
  ///
  /// In en, this message translates to:
  /// **'Unpin Review'**
  String get unpin_review;

  /// No description provided for @request_booking.
  ///
  /// In en, this message translates to:
  /// **'Request Booking'**
  String get request_booking;

  /// No description provided for @inquiries.
  ///
  /// In en, this message translates to:
  /// **'Booking Requests'**
  String get inquiries;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @confirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get confirmed;

  /// No description provided for @declined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get declined;

  /// No description provided for @export_report.
  ///
  /// In en, this message translates to:
  /// **'Export Report'**
  String get export_report;

  /// No description provided for @report_exported.
  ///
  /// In en, this message translates to:
  /// **'Report ready to share'**
  String get report_exported;

  /// No description provided for @low_data_mode.
  ///
  /// In en, this message translates to:
  /// **'Low-Data Mode'**
  String get low_data_mode;

  /// No description provided for @low_data_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Load lighter resized photos to save mobile data.'**
  String get low_data_subtitle;

  /// No description provided for @refresh_cache.
  ///
  /// In en, this message translates to:
  /// **'Refresh Cached Data'**
  String get refresh_cache;

  /// No description provided for @select_language.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get select_language;

  /// No description provided for @light_theme.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light_theme;

  /// No description provided for @dark_theme.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark_theme;

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @data_storage.
  ///
  /// In en, this message translates to:
  /// **'Data & Storage'**
  String get data_storage;

  /// No description provided for @views.
  ///
  /// In en, this message translates to:
  /// **'Views'**
  String get views;

  /// No description provided for @calls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get calls;

  /// No description provided for @routes.
  ///
  /// In en, this message translates to:
  /// **'Routes'**
  String get routes;

  /// No description provided for @min_walk.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min walk'**
  String min_walk(Object minutes);

  /// No description provided for @min_drive.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min drive'**
  String min_drive(Object minutes);

  /// No description provided for @km_away.
  ///
  /// In en, this message translates to:
  /// **'{distance} km away'**
  String km_away(Object distance);

  /// No description provided for @m_away.
  ///
  /// In en, this message translates to:
  /// **'{distance} m away'**
  String m_away(Object distance);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['am', 'en', 'es', 'fr', 'nl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'am':
      return AppLocalizationsAm();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
