import 'package:muntum/models/program_model.dart';
import 'package:muntum/services/program_service.dart';

/// A public program and the server-selected keyword shown in the guest teaser.
class GuestTasteRecommendation {
  const GuestTasteRecommendation({
    required this.program,
    required this.keyword,
  });

  final ProgramModel program;

  /// The API's featuredKeyword.name, not a guess from the program's keywords.
  final String keyword;
}

/// Loads guest cards without changing the server's keyword order or random selection.
class GuestTasteService {
  GuestTasteService({ProgramService? programs})
    : _programs = programs ?? ProgramService();

  final ProgramService _programs;

  Future<List<GuestTasteRecommendation>> load() async {
    final cards = await _programs.fetchRandomTasteProgramCards();
    final seenIds = <String>{};
    return [
      for (final card in cards)
        if (card.program.id.isNotEmpty &&
            !card.program.isEnded &&
            card.program.status == 'ACTIVE' &&
            card.featuredKeyword.name.trim().isNotEmpty &&
            seenIds.add(card.program.id))
          GuestTasteRecommendation(
            program: card.program,
            keyword: card.featuredKeyword.name.trim(),
          ),
    ];
  }
}
