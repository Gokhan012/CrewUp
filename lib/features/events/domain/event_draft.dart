import '../../../core/money.dart';
import 'event.dart';

enum EventFieldError {
  titleRequired,
  titleTooShort,
  titleTooLong,
  descriptionTooLong,
  locationTooLong,
}

/// User input for creating or editing an event.
class EventDraft {
  EventDraft({
    required String title,
    String? description,
    String? location,
    required this.category,
    this.budgetPerPerson,
  }) : title = title.trim(),
       description = _emptyToNull(description),
       location = _emptyToNull(location);

  static const titleMin = 3;
  static const titleMax = 60;
  static const descriptionMax = 500;
  static const locationMax = 100;

  final String title;
  final String? description;
  final String? location;
  final EventCategory category;

  /// Estimated budget per person; null for none.
  final Money? budgetPerPerson;

  List<EventFieldError> validate() => [
    ?validateTitle(title),
    ?validateDescription(description),
    ?validateLocation(location),
  ];

  // Lengths are counted in code points, like Postgres char_length().
  static EventFieldError? validateTitle(String? value) {
    final length = (value ?? '').trim().runes.length;
    if (length == 0) return EventFieldError.titleRequired;
    if (length < titleMin) return EventFieldError.titleTooShort;
    if (length > titleMax) return EventFieldError.titleTooLong;
    return null;
  }

  static EventFieldError? validateDescription(String? value) =>
      (value ?? '').trim().runes.length > descriptionMax
      ? EventFieldError.descriptionTooLong
      : null;

  static EventFieldError? validateLocation(String? value) =>
      (value ?? '').trim().runes.length > locationMax
      ? EventFieldError.locationTooLong
      : null;

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
