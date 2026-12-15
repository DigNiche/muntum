import 'package:muntum/api/api_response.dart';
import 'package:muntum/models/program_model.dart';

/// The server-ranked preview and its explicit recommendation-empty reason.
class VibeMateRecommendations {
  const VibeMateRecommendations({required this.programs, this.emptyReason});

  final PageResponse<ProgramModel> programs;

  /// The raw reason, including future server values unknown to this client.
  final String? emptyReason;

  factory VibeMateRecommendations.fromJson(Map<String, dynamic> json) {
    return VibeMateRecommendations(
      programs: PageResponse.fromJson(json, ProgramModel.fromJson),
      emptyReason: json['emptyReason'] as String?,
    );
  }
}
