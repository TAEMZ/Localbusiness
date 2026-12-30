import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/services/phone_verification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/owner/descriptoin_genarator.dart';
import 'package:localbusiness/views/user/location_utils.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/payment_method_logo.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'pick_location_page.dart';

class BusinessForm extends StatefulWidget {
  final Function(Map<String, dynamic>)? onSubmit;
  final Map<String, dynamic>? business;

  const BusinessForm({super.key, this.onSubmit, this.business});

  @override
  State<BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends State<BusinessForm> {
  static const _paymentLabels = <String>{
    'telebirr',
    'cbe birr',
    'pos card',
    'cash only',
    'card',
    'bank transfer',
  };

  static final _ethiopianPhoneRegex = RegExp(r'^(09|9|2519|7)[0-9]{8}$');

  final _formKey = GlobalKey<FormState>();
  bool _hasSubmitted = false;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  final _openingController = TextEditingController();
  final _closingController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _operatingDaysController = TextEditingController();
  final _priceRangeController = TextEditingController();
  final _landmarkController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _telegramController = TextEditingController();

  String? _selectedCategory;
  String? _selectedPriceTier;
  final Set<String> _selectedAmenities = {};
  List<Map<String, dynamic>> _catalogItems = [];
  final List<String> _categories = const [
    'Restaurant',
    'Hairdresser',
    'Bar',
    'Delivery',
    'Coffee',
    'Shopping',
    'Fitness',
    'Health',
    'Beauty',
    'Entertainment',
  ];

  final List<File> _pickedImages = [];
  List<String> _uploadedImageUrls = [];
  LatLng? _selectedLocation;
  bool _isLoading = false;
  bool _isGenerating = false;
  String? _userEmail;
  String? _locationName;
  bool _showCustomCategoryField = false;

  List<String> get _paymentOptions => BusinessProvider.amenityOptions
      .where((a) => _paymentLabels.contains(a.toLowerCase()))
      .toList();

  List<String> get _practicalAmenityOptions => BusinessProvider.amenityOptions
      .where((a) => !_paymentLabels.contains(a.toLowerCase()))
      .toList();

  @override
  void initState() {
    super.initState();
    _initializeForm();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _openingController.dispose();
    _closingController.dispose();
    _customCategoryController.dispose();
    _ownerNameController.dispose();
    _operatingDaysController.dispose();
    _priceRangeController.dispose();
    _landmarkController.dispose();
    _whatsappController.dispose();
    _telegramController.dispose();
    super.dispose();
  }

  Future<void> _initializeForm() async {
    _userEmail = FirebaseAuth.instance.currentUser?.email;
    final b = widget.business;
    if (b != null) {
      _nameController.text = (b['name'] ?? '').toString();
      _descriptionController.text = (b['description'] ?? '').toString();
      _phoneController.text = (b['phone'] ?? '').toString();
      _cityController.text = (b['city'] ?? '').toString();
      _openingController.text = (b['opening_hours'] ?? '').toString();
      _closingController.text = (b['closing_hours'] ?? '').toString();
      _ownerNameController.text = (b['owner_name'] ?? '').toString();
      _operatingDaysController.text = (b['operating_days'] ?? '').toString();
      _priceRangeController.text = (b['price_range'] ?? '').toString();
      _landmarkController.text = (b['landmark'] ?? '').toString();
      _whatsappController.text = (b['whatsapp'] ?? '').toString();
      _telegramController.text = (b['telegram'] ?? '').toString();
      final tier = (b['priceTier'] ?? '').toString();
      if (BusinessProvider.priceTiers.contains(tier)) {
        _selectedPriceTier = tier;
      }
      _selectedAmenities.addAll(
        ((b['amenities'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString()),
      );
      _catalogItems = ((b['catalog'] as List<dynamic>?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final cat = (b['category'] ?? '').toString();
      if (_categories.contains(cat)) {
        _selectedCategory = cat;
      } else if (cat.isNotEmpty) {
        _showCustomCategoryField = true;
        _customCategoryController.text = cat;
      }
      _uploadedImageUrls = List<String>.from(b['images'] ?? []);

      if (b['location'] != null) {
        final loc = b['location'] as Map<String, dynamic>;
        final lat = (loc['latitude'] as num?)?.toDouble();
        final lng = (loc['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          _selectedLocation = LatLng(lat, lng);
          _locationName = b['locationName']?.toString() ??
              await LocationUtils.getLocationName(lat, lng);
          if (mounted) setState(() {});
        }
      }
    }
  }

  String _localizedCategory(String category, AppLocalizations l) {
    switch (category) {
      case 'Restaurant':
        return l.restaurant;
      case 'Hairdresser':
        return l.hairdresser;
      case 'Bar':
        return l.bar;
      case 'Delivery':
        return l.delivery;
      case 'Coffee':
        return l.coffee;
      case 'Shopping':
        return l.shopping;
      case 'Fitness':
        return l.fitness;
      case 'Health':
        return l.health;
      case 'Beauty':
        return l.beauty;
      case 'Entertainment':
        return l.entertainment;
      default:
        return category;
    }
  }

  IconData _iconForAmenity(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('telebirr') || lower.contains('cbe')) {
      return Icons.phone_android_rounded;
    }
    if (lower.contains('card') || lower.contains('pos')) {
      return Icons.credit_card_rounded;
    }
    if (lower.contains('cash')) return Icons.payments_outlined;
    if (lower.contains('wi-fi') || lower.contains('wifi')) {
      return Icons.wifi_rounded;
    }
    if (lower.contains('parking')) return Icons.local_parking_rounded;
    if (lower.contains('generator') || lower.contains('power')) {
      return Icons.bolt_rounded;
    }
    return Icons.check_rounded;
  }

  void _showMessage(
    String text, {
    bool isError = false,
    bool isSuccess = false,
  }) {
    if (!mounted) return;
    if (isError) {
      Sonner.error(context, text);
    } else if (isSuccess) {
      Sonner.success(context, text);
    } else {
      Sonner.warning(context, text);
    }
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final files = await picker.pickMultiImage();
    if (!mounted || files.isEmpty) return;
    setState(() => _pickedImages.addAll(files.map((f) => File(f.path))));
  }

  Future<void> _uploadImagesToCloudinary() async {
    for (final image in _pickedImages) {
      final url =
          Uri.parse('https://api.cloudinary.com/v1_1/da7hlicdz/image/upload');
      final request = http.MultipartRequest('POST', url)
        ..fields['upload_preset'] = 'cloudinary'
        ..fields['folder'] = 'local_business_app'
        ..files.add(await http.MultipartFile.fromPath('file', image.path));

      final response = await request.send();
      final body = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        final jsonResponse = json.decode(body);
        _uploadedImageUrls.add(jsonResponse['secure_url'] as String);
      } else {
        throw Exception('Image upload failed');
      }
    }
    _pickedImages.clear();
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => PickLocationPage(
          initialLocation: _selectedLocation,
        ),
      ),
    );
    if (result == null) return;
    setState(() {
      _selectedLocation = result;
      _locationName = 'Resolving address...';
    });
    try {
      final name = await LocationUtils.getLocationName(
        result.latitude,
        result.longitude,
      );
      if (!mounted) return;
      setState(() => _locationName = name);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationName = 'Location selected');
    }
  }

  Future<void> _generateDescription() async {
    final category = _showCustomCategoryField
        ? _customCategoryController.text.trim()
        : (_selectedCategory ?? '');

    if (_nameController.text.trim().isEmpty ||
        category.isEmpty ||
        _cityController.text.trim().isEmpty) {
      _showMessage('Fill in name, category, and city first.');
      return;
    }

    setState(() => _isGenerating = true);
    try {
      final desc = await AIDescriptionGenerator.generateDescription(
        name: _nameController.text.trim(),
        category: category,
        city: _cityController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _descriptionController.text = desc);
    } catch (e) {
      _showMessage('Unable to generate description right now.', isError: true);
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _validateAndSubmit() async {
    setState(() => _hasSubmitted = true);

    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) {
      _showMessage('Please review the highlighted fields.');
      return;
    }

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final description = _descriptionController.text.trim();
    final city = _cityController.text.trim();
    final ownerName = _ownerNameController.text.trim();
    final operatingDays = _operatingDaysController.text.trim();
    final priceRange = _priceRangeController.text.trim();
    final opening = _openingController.text.trim();
    final closing = _closingController.text.trim();

    if (_pickedImages.isEmpty && _uploadedImageUrls.isEmpty) {
      return _showMessage('Please add at least one photo.');
    }

    // Pre-publish quality check: block repeated-digit phones & duplicate picked files.
    final repeatedPhoneRegex = RegExp(r'^(09|9|2519|7)(\d)\2{7}$');
    if (repeatedPhoneRegex.hasMatch(phone)) {
      return _showMessage(
        'Please enter a real phone number (repeated digits detected).',
      );
    }
    if (name.length < 3 || RegExp(r'^(.)\1{2,}$').hasMatch(name)) {
      return _showMessage(
        'Please enter a clear business name (at least 3 characters).',
      );
    }
    if (description.length < 15) {
      return _showMessage(
        'Please write a slightly longer description (15+ characters).',
      );
    }
    if (_pickedImages.length > 1) {
      final seenSizes = <int>{};
      for (final f in _pickedImages) {
        final len = f.lengthSync();
        if (!seenSizes.add(len)) {
          return _showMessage(
            'Duplicate photo detected. Please remove identical images before publishing.',
          );
        }
      }
    }

    final category = _showCustomCategoryField
        ? _customCategoryController.text.trim()
        : (_selectedCategory ?? '');
    if (category.isEmpty) return _showMessage('Please select a category.');
    if (_selectedLocation == null) {
      return _showMessage('Please pick a business location on the map.');
    }

    final isEditing = widget.business != null && widget.business!['id'] != null;
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    if (!isEditing) {
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      if (currentUid != null) {
        final verified =
            await PhoneVerificationService.isUserPhoneVerified(currentUid);
        if (!mounted) return;
        if (!verified) {
          Sonner.warning(
            context,
            'Verify your phone first',
            description: 'Owners must verify a +251 number before publishing.',
          );
          return;
        }
      }
    }

    // Warn owners if a similar business already exists within 150m on create.
    if (!isEditing) {
      final dupes = provider.findPotentialDuplicates(
        name: name,
        lat: _selectedLocation!.latitude,
        lng: _selectedLocation!.longitude,
      );
      if (dupes.isNotEmpty) {
        final existingName =
            (dupes.first['name'] ?? 'a nearby listing').toString();
        final proceed = await Sonner.confirm(
          context,
          title: 'Possible Duplicate Found',
          message:
              '"$existingName" is already listed within 150m. Continue creating this listing anyway?',
          confirmLabel: 'Create Anyway',
          cancelLabel: 'Review',
        );
        if (!proceed || !mounted) return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not authenticated');

      if (_pickedImages.isNotEmpty) {
        await _uploadImagesToCloudinary();
      }

      final businessData = <String, dynamic>{
        'name': name,
        'name_lowercase': name.toLowerCase(),
        'description': description,
        'phone': phone,
        'city': city,
        'category': category,
        'images': _uploadedImageUrls,
        'opening_hours': opening,
        'closing_hours': closing,
        'owner_name': ownerName,
        'operating_days': operatingDays,
        'price_range': priceRange,
        if (_selectedPriceTier != null) 'priceTier': _selectedPriceTier,
        'landmark': _landmarkController.text.trim(),
        'whatsapp': _whatsappController.text.trim(),
        'telegram': _telegramController.text.trim(),
        'amenities': _selectedAmenities.toList(),
        'catalog': _catalogItems,
        'creatorId': user.uid,
        'creatorEmail': user.email,
        'location': {
          'latitude': _selectedLocation!.latitude,
          'longitude': _selectedLocation!.longitude,
        },
        'locationName': _locationName,
      };

      if (isEditing) {
        final id = widget.business!['id'] as String;
        await FirebaseFirestore.instance
            .collection('businesses')
            .doc(id)
            .update(businessData);
        provider.upsertBusinessLocally({'id': id, ...businessData});
        _showMessage('Listing updated successfully.', isSuccess: true);
      } else {
        businessData['created_at'] = FieldValue.serverTimestamp();
        final ref = await FirebaseFirestore.instance
            .collection('businesses')
            .add(businessData);
        provider.upsertBusinessLocally({
          'id': ref.id,
          ...businessData,
          'created_at': DateTime.now(),
        });
        await NotificationService.notifyNewListing(
          businessData: businessData,
          businessId: ref.id,
        );
        _showMessage('Listing published successfully.', isSuccess: true);
      }

      widget.onSubmit?.call(businessData);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Failed to save business: $e');
      _showMessage(
        'Failed to save listing. Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _requiredValidator(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final localization = AppLocalizations.of(context)!;
    final isEditing = widget.business != null;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;
    final photoCount = _uploadedImageUrls.length + _pickedImages.length;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(
          isEditing ? 'Edit Listing' : localization.add_business,
          style: AppTypography.display(context, size: 22, letterSpacing: -0.3),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            autovalidateMode: _hasSubmitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                22,
                22,
                22,
                112 + sysBottom,
              ),
              children: [
                // Editorial Opening Eyebrow
                FadeSlideIn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEditing ? 'LISTING MANAGEMENT' : 'NEW SUBMISSION',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isEditing
                            ? 'Keep hours, payments, and prices accurate for Addis visitors.'
                            : 'Present your business with clear photography, pricing, and directions.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // Section 1: Basic Details
                const _SectionHeading(title: 'Basic Details'),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _editorialDecoration(
                    context,
                    label: localization.business_name,
                    hint: 'e.g. Tomoca Coffee Roasters',
                  ),
                  validator: (v) =>
                      _requiredValidator(v, localization.business_name),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue:
                      _showCustomCategoryField ? 'other' : _selectedCategory,
                  isExpanded: true,
                  dropdownColor: scheme.surface,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  style: textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurface,
                  ),
                  decoration: _editorialDecoration(
                    context,
                    label: localization.catagory,
                    hint: 'Select a category',
                  ),
                  validator: (v) {
                    if (_showCustomCategoryField) return null;
                    if (v == null || v.isEmpty) {
                      return 'Select a category';
                    }
                    return null;
                  },
                  items: [
                    ..._categories.map(
                      (cat) => DropdownMenuItem(
                        value: cat,
                        child: Text(_localizedCategory(cat, localization)),
                      ),
                    ),
                    const DropdownMenuItem(
                      value: 'other',
                      child: Text('Other (custom)'),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      if (value == 'other') {
                        _showCustomCategoryField = true;
                        _selectedCategory = null;
                      } else {
                        _showCustomCategoryField = false;
                        _selectedCategory = value;
                      }
                    });
                  },
                ),
                if (_showCustomCategoryField) ...[
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _customCategoryController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    style: textTheme.bodyLarge,
                    decoration: _editorialDecoration(
                      context,
                      label: 'Custom Category',
                      hint: 'Enter your category',
                    ),
                    validator: (v) => _showCustomCategoryField
                        ? _requiredValidator(v, 'Custom category')
                        : null,
                  ),
                ],
                const SizedBox(height: 20),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  style: textTheme.bodyMedium?.copyWith(height: 1.55),
                  decoration: _editorialDecoration(
                    context,
                    label: localization.description,
                    hint: 'Describe your atmosphere, specialties, and service.',
                  ),
                  validator: (v) =>
                      _requiredValidator(v, localization.description),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      minimumSize: const Size(48, 44),
                      foregroundColor: accent,
                    ),
                    onPressed: _isGenerating ? null : _generateDescription,
                    icon: _isGenerating
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          )
                        : Icon(
                            Icons.auto_awesome_outlined,
                            size: 17,
                            color: accent,
                          ),
                    label: Text(
                      _isGenerating
                          ? 'Drafting description...'
                          : 'Draft description with AI',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),

                // Section 2: Contact & Operations
                const _SectionRule(),
                const _SectionHeading(title: 'Contact & Hours'),
                TextFormField(
                  controller: _ownerNameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: textTheme.bodyLarge,
                  decoration: _editorialDecoration(
                    context,
                    label: localization.owners_name,
                    hint: 'Full name',
                  ),
                  validator: (v) =>
                      _requiredValidator(v, localization.owners_name),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.numeric(
                    context,
                    size: 15.5,
                    weight: FontWeight.w500,
                    letterSpacing: 0,
                  ),
                  decoration: _editorialDecoration(
                    context,
                    label: localization.phone,
                    hint: '0912345678',
                  ),
                  validator: (v) {
                    final trimmed = (v ?? '').trim();
                    if (trimmed.isEmpty) return 'Phone number is required';
                    if (!_ethiopianPhoneRegex.hasMatch(trimmed)) {
                      return 'Enter a valid Ethiopian phone (e.g. 0912345678)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _cityController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: textTheme.bodyLarge,
                  decoration: _editorialDecoration(
                    context,
                    label: localization.city,
                    hint: 'e.g. Addis Ababa, Bole',
                  ),
                  validator: (v) => _requiredValidator(v, localization.city),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _openingController,
                        textInputAction: TextInputAction.next,
                        style: AppTypography.numeric(
                          context,
                          size: 15,
                          weight: FontWeight.w500,
                          letterSpacing: 0,
                        ),
                        decoration: _editorialDecoration(
                          context,
                          label: localization.opening_hrs,
                          hint: '08:00 AM',
                        ),
                        validator: (v) => _requiredValidator(v, 'Opening time'),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: TextFormField(
                        controller: _closingController,
                        textInputAction: TextInputAction.next,
                        style: AppTypography.numeric(
                          context,
                          size: 15,
                          weight: FontWeight.w500,
                          letterSpacing: 0,
                        ),
                        decoration: _editorialDecoration(
                          context,
                          label: localization.closing_hrs,
                          hint: '09:00 PM',
                        ),
                        validator: (v) => _requiredValidator(v, 'Closing time'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _operatingDaysController,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        style: textTheme.bodyLarge,
                        decoration: _editorialDecoration(
                          context,
                          label: localization.operating_days,
                          hint: 'Mon – Sat',
                        ),
                        validator: (v) =>
                            _requiredValidator(v, 'Operating days'),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: TextFormField(
                        controller: _priceRangeController,
                        textInputAction: TextInputAction.next,
                        style: AppTypography.numeric(
                          context,
                          size: 15,
                          weight: FontWeight.w500,
                          letterSpacing: 0,
                        ),
                        decoration: _editorialDecoration(
                          context,
                          label: localization.prince_range,
                          hint: '200 – 800 ETB',
                        ),
                        validator: (v) => _requiredValidator(v, 'Price range'),
                      ),
                    ),
                  ],
                ),
                if (_userEmail != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Account: $_userEmail',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _whatsappController,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        style: textTheme.bodyMedium,
                        decoration: _editorialDecoration(
                          context,
                          label: 'WhatsApp (optional)',
                          hint: '+251912345678',
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: TextFormField(
                        controller: _telegramController,
                        textInputAction: TextInputAction.next,
                        style: textTheme.bodyMedium,
                        decoration: _editorialDecoration(
                          context,
                          label: 'Telegram (optional)',
                          hint: '@yourbusiness',
                        ),
                      ),
                    ),
                  ],
                ),

                // Section 3: Photos
                const _SectionRule(),
                _SectionHeading(
                  title: 'Photos',
                  meta: photoCount > 0 ? '$photoCount added' : 'Required',
                ),
                SizedBox(
                  height: 98,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: photoCount + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, index) {
                      if (index == photoCount) {
                        return Semantics(
                          button: true,
                          label: 'Add photos',
                          child: InkWell(
                            onTap: _pickImages,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 98,
                              height: 98,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: scheme.outline,
                                  width: 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 22,
                                    color: accent,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    photoCount == 0 ? 'Add photo' : 'Add more',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      final isRemote = index < _uploadedImageUrls.length;
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 98,
                              height: 98,
                              child: isRemote
                                  ? SmartImage(
                                      url: _uploadedImageUrls[index],
                                      category: _selectedCategory,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.file(
                                      _pickedImages[
                                          index - _uploadedImageUrls.length],
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Semantics(
                              button: true,
                              label: 'Remove photo',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  setState(() {
                                    if (isRemote) {
                                      _uploadedImageUrls.removeAt(index);
                                    } else {
                                      _pickedImages.removeAt(
                                        index - _uploadedImageUrls.length,
                                      );
                                    }
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.black.withValues(alpha: 0.72),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Section 4: Map Location & Landmark
                const _SectionRule(),
                const _SectionHeading(title: 'Location & Landmark'),
                InkWell(
                  onTap: _pickLocation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          _selectedLocation != null
                              ? Icons.location_on_rounded
                              : Icons.add_location_alt_outlined,
                          size: 20,
                          color: _selectedLocation != null
                              ? accent
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedLocation != null
                                    ? (_locationName ?? 'Location pinned')
                                    : localization.pick_location,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: _selectedLocation != null
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: _selectedLocation != null
                                      ? scheme.onSurface
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _selectedLocation != null
                                    ? 'Tap to adjust pin on map'
                                    : 'Required so visitors can route to your door',
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  color: scheme.outline.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _landmarkController,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  style: textTheme.bodyMedium,
                  decoration: _editorialDecoration(
                    context,
                    label: 'Landmark Hint (optional)',
                    hint: 'e.g. Behind Edna Mall, 200m past Friendship',
                  ),
                ),

                // Section 5: Budget Tier (Open underline selector — zero pills)
                const _SectionRule(),
                const _SectionHeading(title: 'Budget Tier'),
                Row(
                  children: BusinessProvider.priceTiers.map((tier) {
                    final selected = _selectedPriceTier == tier;
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected,
                        label: '$tier price tier',
                        child: InkWell(
                          onTap: () => setState(
                            () => _selectedPriceTier = selected ? null : tier,
                          ),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: selected ? accent : scheme.outline,
                                  width: selected ? 2.2 : 1,
                                ),
                              ),
                            ),
                            child: Text(
                              tier,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                // Section 6: Payment Methods (open icon + label rows)
                const _SectionRule(),
                const _SectionHeading(
                  title: 'Payment Methods',
                  meta: 'Shown on listing',
                ),
                Column(
                  children: List.generate(_paymentOptions.length, (i) {
                    final method = _paymentOptions[i];
                    final selected = _selectedAmenities.contains(method);
                    return _OpenToggleRow(
                      leading: PaymentMethodLogo(method: method, size: 24),
                      icon: _iconForAmenity(method),
                      label: method,
                      selected: selected,
                      accent: accent,
                      showDivider: i < _paymentOptions.length - 1,
                      onTap: () => setState(() {
                        if (selected) {
                          _selectedAmenities.remove(method);
                        } else {
                          _selectedAmenities.add(method);
                        }
                      }),
                    );
                  }),
                ),

                // Section 7: Amenities (open icon + label rows)
                const _SectionRule(),
                const _SectionHeading(title: 'Amenities'),
                Column(
                  children:
                      List.generate(_practicalAmenityOptions.length, (i) {
                    final item = _practicalAmenityOptions[i];
                    final selected = _selectedAmenities.contains(item);
                    return _OpenToggleRow(
                      icon: _iconForAmenity(item),
                      label: item,
                      selected: selected,
                      accent: accent,
                      showDivider: i < _practicalAmenityOptions.length - 1,
                      onTap: () => setState(() {
                        if (selected) {
                          _selectedAmenities.remove(item);
                        } else {
                          _selectedAmenities.add(item);
                        }
                      }),
                    );
                  }),
                ),

                // Section 8: Menu / Services & Prices (hairline ETB list)
                const _SectionRule(),
                _SectionHeading(
                  title: 'Menu & Prices',
                  trailing: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(48, 44),
                    ),
                    onPressed: _openCatalogSheet,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add item'),
                  ),
                ),
                if (_catalogItems.isEmpty)
                  Text(
                    'Add signature dishes, drinks, or services with ETB prices so visitors can browse before visiting.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  )
                else
                  Column(
                    children: List.generate(_catalogItems.length, (i) {
                      final item = _catalogItems[i];
                      final price = (item['price'] as num?)?.toDouble() ?? 0;
                      final grp = (item['category'] ?? '').toString().trim();
                      final desc =
                          (item['description'] ?? '').toString().trim();
                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (item['name'] ?? '').toString(),
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (grp.isNotEmpty ||
                                          desc.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          [
                                            if (grp.isNotEmpty) grp,
                                            if (desc.isNotEmpty) desc,
                                          ].join(' · '),
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '${price.toStringAsFixed(0)} ETB',
                                  style: AppTypography.numeric(
                                    context,
                                    size: 13.5,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove item',
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  onPressed: () =>
                                      setState(() => _catalogItems.removeAt(i)),
                                ),
                              ],
                            ),
                          ),
                          if (i < _catalogItems.length - 1)
                            Divider(
                              height: 1,
                              color: scheme.outline.withValues(alpha: 0.55),
                            ),
                        ],
                      );
                    }),
                  ),
              ],
            ),
          ),

          // Pinned Bottom Action Bar (clears Android gesture/nav chrome)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                22,
                12,
                22,
                14 + sysBottom,
              ),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(color: scheme.outline, width: 1),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _validateAndSubmit,
                  child: Text(
                    isEditing ? 'Save Changes' : 'Publish Listing',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (_isLoading)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.35),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: accent),
                        const SizedBox(height: 14),
                        Text(
                          isEditing
                              ? 'Updating listing...'
                              : 'Publishing listing...',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openCatalogSheet() async {
    final added = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => const _CatalogItemSheet(),
    );
    if (added != null && mounted) {
      setState(() => _catalogItems.add(added));
    }
  }
}

InputDecoration _editorialDecoration(
  BuildContext context, {
  required String label,
  String? hint,
}) {
  final scheme = Theme.of(context).colorScheme;
  final accent = AppColors.accentOf(context);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: false,
    fillColor: Colors.transparent,
    alignLabelWithHint: true,
    contentPadding: const EdgeInsets.only(top: 6, bottom: 10),
    labelStyle: TextStyle(
      fontSize: 13.5,
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    ),
    floatingLabelStyle: TextStyle(
      fontSize: 12,
      color: accent,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
    hintStyle: TextStyle(
      fontSize: 14.5,
      color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
    ),
    enabledBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: scheme.outline, width: 1),
    ),
    focusedBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: accent, width: 1.6),
    ),
    errorBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: scheme.error, width: 1.2),
    ),
    focusedErrorBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: scheme.error, width: 1.6),
    ),
    errorStyle: TextStyle(
      fontSize: 12,
      color: scheme.error,
      fontWeight: FontWeight.w500,
    ),
  );
}

class _SectionRule extends StatelessWidget {
  const _SectionRule();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Divider(height: 1, color: scheme.outline),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String? meta;
  final Widget? trailing;

  const _SectionHeading({
    required this.title,
    this.meta,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.display(
                context,
                size: 20,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (trailing != null)
            trailing!
          else if (meta != null)
            Text(
              meta!.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _OpenToggleRow extends StatelessWidget {
  final Widget? leading;
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final bool showDivider;
  final VoidCallback onTap;

  const _OpenToggleRow({
    this.leading,
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Semantics(
          toggled: selected,
          button: true,
          label: label,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    leading ??
                        Icon(
                          icon,
                          size: 19,
                          color: selected ? accent : scheme.onSurfaceVariant,
                        ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        label,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? scheme.onSurface
                              : scheme.onSurface.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 20,
                      color: selected ? accent : scheme.outline,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: scheme.outline.withValues(alpha: 0.5),
          ),
      ],
    );
  }
}

class _CatalogItemSheet extends StatefulWidget {
  const _CatalogItemSheet();

  @override
  State<_CatalogItemSheet> createState() => _CatalogItemSheetState();
}

class _CatalogItemSheetState extends State<_CatalogItemSheet> {
  final _sheetFormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _catCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submitItem() {
    if (!(_sheetFormKey.currentState?.validate() ?? false)) return;
    final price = double.parse(_priceCtrl.text.trim());
    Navigator.pop(context, <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'price': price,
      'category': _catCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        22 + (bottomInset > sysBottom ? bottomInset : sysBottom),
      ),
      child: Form(
        key: _sheetFormKey,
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
              'Add Menu Item',
              style: AppTypography.display(context, size: 22),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: _editorialDecoration(
                context,
                label: 'Item or Service Name',
                hint: 'e.g. Macchiato, Special Kitfo, Haircut',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter an item or service name'
                  : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    style: AppTypography.numeric(
                      context,
                      size: 15,
                      weight: FontWeight.w500,
                      letterSpacing: 0,
                    ),
                    decoration: _editorialDecoration(
                      context,
                      label: 'Price (ETB)',
                      hint: '120',
                    ),
                    validator: (v) {
                      final parsed = double.tryParse((v ?? '').trim());
                      if (parsed == null || parsed <= 0) {
                        return 'Enter valid ETB';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: TextFormField(
                    controller: _catCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: _editorialDecoration(
                      context,
                      label: 'Group (optional)',
                      hint: 'Hot Drinks, Mains',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descCtrl,
              maxLines: 2,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: _editorialDecoration(
                context,
                label: 'Short Note (optional)',
                hint: 'Portion size or preparation note',
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _submitItem,
                child: const Text(
                  'Add to Menu',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
