/// Timezone-aware (`Africa/Addis_Ababa`, UTC+3) business hours evaluator
/// supporting owner quick-status overrides (temporarily closed, holiday hours,
/// and Fasting Menu / Tsom indicator).
class BusinessHoursStatus {
  final bool isOpen;
  final bool isKnown;
  final bool isTemporarilyClosed;
  final String label;
  final String detail;

  const BusinessHoursStatus({
    required this.isOpen,
    required this.isKnown,
    this.isTemporarilyClosed = false,
    required this.label,
    required this.detail,
  });

  static const unknown = BusinessHoursStatus(
    isOpen: false,
    isKnown: false,
    label: 'Hours unavailable',
    detail: '',
  );
}

class BusinessHours {
  BusinessHours._();

  static const _dayIndex = <String, int>{
    'mon': 1,
    'monday': 1,
    'tue': 2,
    'tues': 2,
    'tuesday': 2,
    'wed': 3,
    'wednesday': 3,
    'thu': 4,
    'thur': 4,
    'thurs': 4,
    'thursday': 4,
    'fri': 5,
    'friday': 5,
    'sat': 6,
    'saturday': 6,
    'sun': 7,
    'sunday': 7,
  };

  /// Current local wall-clock time in Addis Ababa (UTC+3, no DST).
  static DateTime nowInAddis() {
    return DateTime.now().toUtc().add(const Duration(hours: 3));
  }

  static bool hasFastingMenu(Map<String, dynamic> business) =>
      business['fastingMenu'] == true;

  static String holidayHoursNote(Map<String, dynamic> business) =>
      (business['holidayHoursNote'] ?? '').toString().trim();

  static int? _parseMinutes(String raw) {
    final s = raw.trim().toUpperCase().replaceAll('.', ':');
    if (s.isEmpty) return null;
    final m = RegExp(r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)?$').firstMatch(s);
    if (m == null) return null;
    var hour = int.tryParse(m.group(1) ?? '');
    final minute = int.tryParse(m.group(2) ?? '0') ?? 0;
    final meridiem = m.group(3);
    if (hour == null || minute < 0 || minute > 59) return null;

    if (meridiem == 'PM' && hour < 12) hour += 12;
    if (meridiem == 'AM' && hour == 12) hour = 0;
    if (hour < 0 || hour > 24) return null;
    if (hour == 24 && minute == 0) return 1440;
    return hour * 60 + minute;
  }

  static bool _isOpenOnWeekday(String operatingDaysRaw, int weekday) {
    final raw = operatingDaysRaw.trim().toLowerCase();
    if (raw.isEmpty ||
        raw.contains('daily') ||
        raw.contains('every day') ||
        raw.contains('everyday') ||
        raw.contains('24/7')) {
      return true;
    }

    // Handle range patterns such as "Mon - Sat", "Monday - Friday"
    final rangeMatch = RegExp(r'([a-z]+)\s*[–\-—to]+\s*([a-z]+)').firstMatch(raw);
    if (rangeMatch != null) {
      final start = _dayIndex[rangeMatch.group(1)];
      final end = _dayIndex[rangeMatch.group(2)];
      if (start != null && end != null) {
        if (start <= end) {
          return weekday >= start && weekday <= end;
        }
        return weekday >= start || weekday <= end;
      }
    }

    final mentioned = <int>{};
    for (final token in raw.split(RegExp(r'[\s,/&]+'))) {
      final idx = _dayIndex[token];
      if (idx != null) mentioned.add(idx);
    }
    if (mentioned.isNotEmpty) {
      return mentioned.contains(weekday);
    }
    return true;
  }

  static BusinessHoursStatus evaluate(
    Map<String, dynamic> business, {
    DateTime? at,
  }) {
    if (business['temporarilyClosed'] == true) {
      final note = holidayHoursNote(business);
      return BusinessHoursStatus(
        isOpen: false,
        isKnown: true,
        isTemporarilyClosed: true,
        label: 'Temporarily closed',
        detail: note.isNotEmpty ? note : 'Check back soon',
      );
    }

    final openRaw = (business['opening_hours'] ?? '').toString().trim();
    final closeRaw = (business['closing_hours'] ?? '').toString().trim();
    final daysRaw = (business['operating_days'] ?? '').toString().trim();
    final note = holidayHoursNote(business);

    if (openRaw.toLowerCase().contains('24') &&
        openRaw.toLowerCase().contains('hour')) {
      return BusinessHoursStatus(
        isOpen: true,
        isKnown: true,
        label: 'Open 24h',
        detail: note.isNotEmpty ? note : 'Always open',
      );
    }

    final openMin = _parseMinutes(openRaw);
    final closeMin = _parseMinutes(closeRaw);
    if (openMin == null || closeMin == null) {
      if (note.isNotEmpty) {
        return BusinessHoursStatus(
          isOpen: false,
          isKnown: true,
          label: 'Special hours',
          detail: note,
        );
      }
      return BusinessHoursStatus.unknown;
    }

    final now = at ?? nowInAddis();
    final openToday = _isOpenOnWeekday(daysRaw, now.weekday);
    final nowMin = now.hour * 60 + now.minute;

    bool withinHours;
    if (closeMin > openMin) {
      withinHours = nowMin >= openMin && nowMin < closeMin;
    } else if (closeMin < openMin) {
      withinHours = nowMin >= openMin || nowMin < closeMin;
    } else {
      withinHours = true;
    }

    final isOpen = openToday && withinHours;
    final defaultDetail = isOpen ? 'Closes $closeRaw' : 'Opens $openRaw';
    return BusinessHoursStatus(
      isOpen: isOpen,
      isKnown: true,
      label: isOpen ? 'Open now' : 'Closed',
      detail: note.isNotEmpty ? '$defaultDetail · $note' : defaultDetail,
    );
  }
}
