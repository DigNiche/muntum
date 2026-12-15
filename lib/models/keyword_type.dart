/// The keyword types accepted by the management API.
enum KeywordType {
  theme('테마'),
  situation('상황'),
  subject('주제');

  const KeywordType(this.apiValue);

  /// The Korean string used for both display and API requests.
  final String apiValue;

  /// Finds a supported type without assigning a default to unknown values.
  static KeywordType? fromApiValue(String? value) {
    for (final type in values) {
      if (type.apiValue == value) return type;
    }
    return null;
  }
}
