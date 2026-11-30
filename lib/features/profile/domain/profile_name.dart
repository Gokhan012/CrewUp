enum ProfileNameError { required, tooLong }

abstract final class ProfileName {
  static const max = 100;

  static int length(String value) => value.trim().runes.length;

  static ProfileNameError? validate(String value) {
    final n = length(value);
    if (n == 0) return ProfileNameError.required;
    if (n > max) return ProfileNameError.tooLong;
    return null;
  }
}
