import 'package:muntum/models/keyword_model.dart';
import 'package:muntum/services/keyword_service.dart';
import 'package:muntum/services/taste_service.dart';

const vibeEditKeywords = [
  KeywordModel(id: '1', name: '가만히 못 있는 편'),
  KeywordModel(id: '2', name: '감성 낭만 충전'),
  KeywordModel(id: '3', name: '갓생살기'),
  KeywordModel(id: '4', name: '그 순간에 몰입'),
  KeywordModel(id: '5', name: '사진맛집'),
];

class VibeEditKeywordService extends KeywordService {
  @override
  Future<List<KeywordModel>> fetchTaggedKeywords() async => vibeEditKeywords;
}

class VibeEditTasteService extends TasteService {
  List<KeywordModel> selected = vibeEditKeywords.take(3).toList();
  final saves = <List<String>>[];
  @override
  Future<TasteKeywordResult> fetchMyKeywords() async =>
      TasteKeywordResult(selectedKeywords: selected);
  @override
  Future<TasteKeywordResult> saveMyKeywords(List<String> keywordNames) async {
    saves.add(List.of(keywordNames));
    selected = vibeEditKeywords
        .where((k) => keywordNames.contains(k.name))
        .toList();
    return TasteKeywordResult(selectedKeywords: selected);
  }
}
