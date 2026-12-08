import 'package:muntum/models/feed_content.dart';

/// Figma-only fixtures, kept outside widgets for replacement by an API adapter.
abstract final class FeedPreviewData {
  /// The five covers shown in the supplied feed and editor-pick list.
  static const editorPicks = <EditorPickData>[
    EditorPickData(
      id: 'relaxed-exhibitions',
      title: '복잡한 건 다음에 볼게요\n편하게 보기 좋은 전시',
      detailTitle: '복잡한건 다음에 볼게요\n편하게 보기 좋은 전시',
      programCount: 3,
      description:
          '요즘 머릿속이 복잡하지 않으신가요?\n'
          '쉬는 날만큼은 이것저것 생각하지 않고 편하게 보내고 싶을 때가 있습니다. '
          '그런날 보기 좋은 전시, 어려운 해석에 대한 부담은 내려놓고 그림과 사진에 담긴 자연을 감상해보세요.',
      // Figma shows a count of three on the cover but four rows in the detail.
      programs: [
        FeedProgramData(
          title: '조은원화전 《오늘의 정원》',
          venue: '그라운드시소 이스트',
          dateText: '26.07.17-26.11.29',
        ),
        FeedProgramData(
          title: '성률 기획전 《여름을 닮은 우리》',
          venue: '그라운드시소 한남',
          dateText: '26.04..30-26.11.22',
        ),
        FeedProgramData(
          title: '표기식 사진전 《빛은 어떻게 떨어졌길래 모두 다르게 반짝여서》',
          venue: '그라운드시소 센트럴',
          dateText: '26.09.23-27.03.01',
        ),
        FeedProgramData(
          title: '표기식 사진전 《빛은 어떻게 떨어졌길래 모두 다르게 반짝여서》',
          venue: '그라운드시소 센트럴',
          dateText: '26.09.23-27.03.01',
        ),
      ],
    ),
    // Other detail descriptions/programs were not supplied in the design.
    EditorPickData(
      id: 'kind-words',
      title: '마음이 좀 지쳤다면\n다정한 문장이 남는 북토크',
      programCount: 3,
    ),
    EditorPickData(
      id: 'accessible-art',
      title: '예술은 잘 모르지만\n설명 없이도 즐거운 전시',
      programCount: 3,
    ),
    EditorPickData(
      id: 'enjoy-alone',
      title: '혼자라서 오히려 좋아\n혼자 가도 어색하지 않은 프로그램',
      programCount: 3,
    ),
    EditorPickData(
      id: 'after-work',
      title: '퇴근하고 가볍게\n저녁 7시 이후에도 열려 있는 곳',
      programCount: 3,
    ),
  ];

  /// The three non-interactive curator notes from the supplied design.
  static const curatorPosts = <CuratorFeedPostData>[
    CuratorFeedPostData(
      id: 'kaws-note',
      author: '이초홍',
      dateText: '작성일 26.12.12',
      title: '거리에서 미술관으로, 카우스가 그리는‘사이좋게 싸우는’우리들의 초상',
      body:
          "팝 아티스트 카우스(KAWS)의 시그니처인 'X' 자 눈을 모티브로 한 이번 전시는 "
          '귀엽고 친숙한 캐릭터 형상 뒤에 숨겨진 현대인의 고독과 불안, 관계의 미묘한 감정을 조명합니다. '
          '화려한 색감의 평면 회화부터 공간을 압도하는 대형 조각에 이르기까지 다채로운 연출을 통해 '
          '캐릭터들이 자아내는 고독과 위로의 서사를 직관적으로 경험할 수 있으며, 스트리트 문화와 '
          '순수 미술의 경계를 허문 카우스만의 유머러스하면서도 감각적인 팝아트 세계관을 한자리에서 깊이 있게 만날 수 있습니다.',
      photoCount: 3,
      program: FeedProgramData(title: 'X눈의 카우스:특별전 ', venue: '스페이스K 서울'),
      likeCount: 1,
      isLiked: true,
    ),
    CuratorFeedPostData(
      id: 'brad-walls-note',
      author: '김진영',
      dateText: '작성일 26.12.12',
      title: '익숙했던 일상이 낯선 패턴과 움직임으로 변한다',
      body:
          '수영장 물속에 뛰어들 때, 테니스 코트를 뛰어다닐 때 우리는 그 풍경이 얼마나 완벽하게 '
          '아름다운지 전혀 알지 못합니다. 땅 위에 서 있는 동안에는요.\n'
          '하지만 카메라를 머리 꼭대기, 저 높은 하늘로 띄워 90도 수직으로 내리꽂는 순간? '
          '눈앞에 거짓말 같은 장면이 펼쳐집니다. 브래드 월스의 사진전은 바로 그 ‘새의 시선(Top-down)’을 훔쳐보는 전시입니다.',
      photoCount: 4,
      program: FeedProgramData(title: '브래드 월스 사진전', venue: '그라운드시소 용산'),
      likeCount: 4,
    ),
    CuratorFeedPostData(
      id: 'warm-moment-note',
      author: '이초홍',
      dateText: '작성일 26.12.12',
      title: '찰나의 온기를 머금은 시간',
      body:
          '화려한 기교나 자극적인 연출 대신, 관람자가 그림 속 시간대에 자연스럽게 스며들도록 '
          '구성되어 있습니다. 은은한 조도 아래 걸린 작품들은 마치 오랜 시간 기억 한구석에 '
          '묻어두었던 일기장을 한 장씩 넘겨보는 듯한 정취를 자아냅니다. 관람 동선 역시 서두르지 '
          '않고 한 작품 앞에 오래 머물며 빛의 각도에 따른 색조의 변화를 관찰하기에 좋습니다.',
      program: FeedProgramData(title: '《조은 원화전: 오늘의 정원》', venue: '그라운드시소 이스트'),
      likeCount: 0,
    ),
  ];
}
