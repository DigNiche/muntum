import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/models/program_model.dart';

/// A randomly selected program paired with the keyword that selected it.
class TasteProgramCard {
  const TasteProgramCard({
    required this.program,
    required this.featuredKeyword,
  });

  final ProgramModel program;
  final KeywordModel featuredKeyword;

  factory TasteProgramCard.fromJson(Map<String, dynamic> json) =>
      TasteProgramCard(
        program: ProgramModel.fromJson(
          Map<String, dynamic>.from(json['program'] as Map),
        ),
        featuredKeyword: KeywordModel.fromJson(
          Map<String, dynamic>.from(json['featuredKeyword'] as Map),
        ),
      );
}
