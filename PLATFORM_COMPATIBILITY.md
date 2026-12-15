# 플랫폼 호환성 대응 — 2026-12-15

`codex/platform-compatibility` 별도 작업 공간에서 검증한 뒤 원래 `explore` 작업 폴더에 통합했다. 이 문서는 로컬 검증 기록이며, 원격 통합 상태와 GitHub 검사 결과는 Git 이력과 PR 검사에서 확인한다. 이미 생성된 업로드 파일·배포 계정·운영 API 데이터·전역 Flutter/Java 설정은 변경하지 않았다. 버전은 사용자가 설정한 1.2.0(29)를 유지했다.

**전체 Kotlin 전환이 완료된 상태는 아니다.** 네이버 지도 등 아래 플러그인이 남아 있으므로 Flutter/AGP/Gradle의 다음 메이저 버전을 바로 올리면 안 된다. 아래 로컬 검증과 GitHub runner 검증은 구분한다.

## 적용한 대응

| 항목 | 변경 | 확인 범위 |
| --- | --- | --- |
| Apple 로그인 | `sign_in_with_apple` 8.1.0 → 8.2.0, 잠금 파일 갱신 | Android의 자체 KGP 선언 경고에서 제외됨. iOS Release 컴파일 성공. 실제 Apple 계정 재로그인은 미검증 |
| Android 서명 | 서명 파일이 없더라도 Debug 구성 허용. Release는 `validateReleaseSigning`으로 중단 | 원래 Debug의 `null cannot be cast` 실패 재현 후 해결. Debug 키로 Release에 우회 서명하는 설정 제거 |
| Java 실행 환경 | macOS는 Android Studio JBR을 사용하고, 명시적 `MUNTUM_JAVA_HOME`으로 덮어쓰기 가능 | 전역 Java 26의 class major 70 실패 재현. JBR 21에서 점검 성공. 전역 환경은 유지 |
| Jetifier | AndroidX 의존성 트리 확인 후 비활성화 | Debug 네이티브 빌드 재검증. 오래된 Jetifier opt-in에 의존하지 않음 |
| 의존성 범위 | `material_ui`, `cupertino_ui`의 `any` 제거, 현재 메이저 범위로 제한 | 기존 잠금 버전 유지. `pub get --enforce-lockfile` 검증 |
| 회귀 방지 | Gradle 점검 작업·실행 스크립트·9개 단위 테스트 추가 | 실제 Gradle 현재 모드와 엄격 모드, 서명 누락 분기 별도 확인 |
| CI | 고정 Flutter 3.47.9, Java 17, 읽기 전용 권한, 고정된 Action 커밋 | YAML 파싱 및 대응 로컬 명령 검증. GitHub/Linux runner 실행은 아직 안 함 |

## 현재 기준과 남은 차단 요인

검증 기준은 Flutter 3.47.9 / Dart 3.13.7, AGP 9.0.1, Gradle 9.1.0, KGP 2.3.20, 로컬 Android Studio JBR 21, Xcode 27.2, iOS 최소 15.0이다. CI의 Java 17은 아직 실제 GitHub 환경에서 검증하지 않았다.

| 남은 항목 | 실제 확인 내용 | 필요한 후속 조치 |
| --- | --- | --- |
| 자체 KGP 선언 | `firebase_analytics`, `firebase_remote_config`, `flutter_image_compress_common`, `flutter_naver_map` 4개 | 조건부 선언과 무조건 선언을 구분해야 한다. Firebase·압축 플러그인은 조건부 대응 코드가 있지만 현재 legacy 모드에서는 KGP 사용. 네이버 지도는 무조건 적용하므로 전역 built-in Kotlin 활성화 금지 |
| Java 8 타깃 | `flutter_naver_map`, `geolocator_android` | 플러그인의 Java/Kotlin 타깃을 함께 올린 공식 업데이트 검증. 앱에서 경고를 숨기거나 모든 하위 모듈의 타깃을 강제 변경하지 않음 |
| AGP/Gradle 10 | `builtInKotlin=false`, `newDsl=false` 제거 예정 경고와 플러그인 Groovy 문법 경고 확인 | 플러그인 전환 후 별도 브랜치에서 양 플랫폼 빌드. 현재 임시 호환 플래그를 먼저 삭제하면 안 됨 |
| Firebase 다음 메이저 | 공식 변경 이력에 네이티브 SDK 메이저 및 Android 최소 SDK 변경 명시 | 관련 패키지를 묶어서 검증해야 함. 이번에는 Firebase 전체 메이저 업데이트를 적용하지 않음 |
| 중단된 Markdown 패키지 | `flutter_markdown` 공식 페이지에서 discontinued 및 `flutter_markdown_plus` 대체 안내 확인 | 약관·공지 화면의 링크/제목/목록/스크롤/문서 내용 표시를 비교한 뒤 전환. 이번 변경에는 미포함 |
| iOS 플러그인 경고 | Firebase·지도·위치·이미지 관련 외부 코드의 사용 중단 API/타입 경고 | 공식 패치 추적 후 개별 검증. `.pub-cache`나 Pods 원본을 임의 수정하지 않음. Xcode 권장 설정 안내도 강제로 숨기지 않음 |
| 클라이언트 설정 | `.env`는 Flutter asset이며 장소 검색 코드가 `NAVER_SEARCH_CLIENT_SECRET`를 읽을 수 있음 | 실제 secret을 넣으면 추출 가능. 필요한 경우 서버 프록시로 옮기고 실제 키 노출 여부는 별도 확인. 이번에는 값을 출력하거나 키를 교체하지 않음 |

## 점검 실행

새 체크아웃에서는 배포용 비밀키 없이도 검증할 수 있다. 아래 `.env.example`은 빈 설정이므로 실제 지도/로그인/API 동작 확인용은 아니다.

```bash
cp .env.example .env
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --debug --no-pub
bash tool/check_android_compatibility.sh
flutter build ios --release --no-codesign --no-pub
```

Gradle wrapper는 Flutter가 준비하는 로컬 파일이므로 처음에는 Debug 빌드를 먼저 실행한다. 점검 스크립트는 전역 Java 설정을 변경하지 않는다. 다른 JDK를 사용할 때는 `MUNTUM_JAVA_HOME`에 SDK 경로를 지정한다.

```bash
MUNTUM_JAVA_HOME='/Applications/Android Studio.app/Contents/jbr/Contents/Home' bash tool/check_android_compatibility.sh
bash tool/check_android_compatibility.sh --strict
bash tool/check_android_compatibility.sh --check-release-signing
```

일반 점검 성공은 **현행 legacy 지원 범위에서 빌드 가능**하다는 뜻이다. `--strict`는 현재 플러그인 4개 때문에 실패하는 것이 맞다. 이는 숨긴 실패가 아니라 다음 Kotlin 전환을 막는 사전 검증이다. 서명이 없는 CI에서 `--check-release-signing`은 설정 누락 안내와 함께 실패해야 하며, Debug 키로 대체하면 안 된다.

Gradle 점검은 실제로 해결된 하위 프로젝트를 읽고, Java 타깃과 빌드 파일의 KGP 선언을 함께 확인한다. Flutter가 legacy 모드에서 자동 주입한 KGP는 자체 선언과 구분한다. 임의의 동적 플러그인 적용 코드 전체를 해석하는 도구는 아니므로 새 플러그인은 네이티브 빌드와 함께 검토해야 한다.

## 검증 증거와 판단

| 증거 | 재현 명령 / 관찰 | 판단과 조치 |
| --- | --- | --- |
| E1 | 서명 설정 없는 별도 체크아웃에서 `flutter build apk --debug` → `null cannot be cast to non-null type kotlin.String` | F1: 서명 로딩이 Debug까지 차단. 서명을 선택적으로 구성하고 Release에 명시적 검증 작업 연결 |
| E2 | 수정 후 같은 Debug 빌드 성공, `--check-release-signing`은 설정 누락을 정확히 안내 | F1 검증. Release 성공이나 실제 배포 검증으로 해석하지 않음 |
| E3 | 기본 Java 26의 Gradle 실행 → `Unsupported class file major version 70` | F2: 직접 Gradle 실행과 Flutter가 쓰는 JBR이 달랐음. 검사 실행 환경 분리 및 17–25 범위 검사 |
| E4 | JBR 21에서 일반 호환성 점검 성공, 엄격 모드는 플러그인 4개를 지목하며 실패 | F2 및 전환 차단 요인 검증. 전역 Java나 호환 플래그를 임의 변경하지 않음 |
| E5 | 전체 테스트 902개 통과, 정적 검사 `No issues found`, Android Debug 및 iOS unsigned Release 컴파일 성공 | 코드/컴파일 수준 검증. 실제 기기 로그인, 위치 권한, 이미지 압축, Linux CI, 스토어 검증은 별도 |

검증 경로는 **깨끗한 서명 없는 작업 공간 → 오류 재현(E1/E3) → 국소 수정 → 같은 네이티브 명령 재실행(E2/E4/E5)** 순서다. 기존 업로드용 파일을 재생성하지 않았고 서명 자료를 별도 작업 공간에 복사하지 않았다.

## 배포 전에 남은 확인 순서

1. `explore`에 통합한 관련 변경을 검증한 뒤 `main`에 병합한다. 이미 생성된 1.2.0(29) 업로드 파일에는 소급 적용하지 않는다.
2. GitHub PR에서 두 CI 작업이 실제로 실행되는지 확인한다. 현재 워크플로는 PR 또는 수동 실행만 있으며 일정 실행이나 배포 동작이 없다.
3. Android 실제 기기에서 지도·위치 권한·이미지 선택/압축·카카오 로그인, iPhone에서 Apple 로그인 및 재인증을 확인한다. Android Apple 버튼 노출 정책은 변경하지 않았다.
4. 배포 서명이 있는 안전한 환경에서 Android Release APK/AAB 및 iOS Archive/서명을 다시 검증한다. 이번 호환성 브랜치에서 서명된 Release를 배포했다고 주장하지 않는다.
5. 네이버 지도 및 관련 플러그인 전환이 준비되면 엄격 점검을 통과시킨 뒤 Flutter/AGP/Gradle 업데이트를 진행한다. 외부 저장소에 이슈를 등록하거나 운영 키를 변경하는 작업은 하지 않았다.

## 공식 자료

- [Flutter built-in Kotlin 전환 및 플러그인 검증](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers)
- [Apple 로그인 8.2.0 변경 이력](https://pub.dev/packages/sign_in_with_apple/changelog)
- [네이버 지도 변경 이력](https://pub.dev/packages/flutter_naver_map/changelog)
- [Firebase Core 변경 이력](https://pub.dev/packages/firebase_core/changelog)
- [중단된 Flutter Markdown 패키지 안내](https://pub.dev/packages/flutter_markdown)
- [GitHub runner 환경 목록](https://github.com/actions/runner-images)
