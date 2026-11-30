/// A user profile. Maps 1:1 to a row of the future `profiles` table
/// (id, full_name, email, avatar_url).
class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.avatarUrl,
  });

  final String id;
  final String fullName;
  final String email;

  /// The profile photo: a local file path in fake mode, a URL once there is
  /// a storage bucket; null without a photo.
  final String? avatarUrl;

  /// First word of [fullName], used in greetings.
  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  AppUser copyWith({String? fullName, String? Function()? avatarUrl}) =>
      AppUser(
        id: id,
        fullName: fullName ?? this.fullName,
        email: email,
        avatarUrl: avatarUrl != null ? avatarUrl() : this.avatarUrl,
      );

  @override
  bool operator ==(Object other) =>
      other is AppUser &&
      other.id == id &&
      other.fullName == fullName &&
      other.email == email &&
      other.avatarUrl == avatarUrl;

  @override
  int get hashCode => Object.hash(id, fullName, email, avatarUrl);

  @override
  String toString() => 'AppUser($id, $fullName, $email)';
}
