import 'package:material_ui/material_ui.dart';
import 'package:muntum/components/content_skeleton.dart';
import 'package:muntum/components/profile_avatar.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/components/button_solid.dart';
import 'package:muntum/components/page_header.dart';
import 'package:muntum/constants/border_radius.dart';
import 'package:muntum/constants/colors.dart';
import 'package:muntum/constants/typography.dart';
import 'package:muntum/screens/mypage/audience/keyword_change_screen.dart';
import 'package:muntum/screens/mypage/audience/report_list_screen.dart';
import 'package:muntum/screens/mypage/common/announcement_screen.dart';
import 'package:muntum/screens/mypage/common/components/profile_menu_item.dart';
import 'package:muntum/screens/mypage/curator/components/curator_welcome_card.dart';
import 'package:muntum/screens/mypage/curator/curation_write_screen.dart';
import 'package:muntum/screens/mypage/curator/written_program_list_page.dart';
import 'package:muntum/screens/mypage/manager/announcement_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/curator_application_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/curation_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/editor_pick_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/keyword_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/program_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/program_report_manage_screen.dart';
import 'package:muntum/screens/mypage/manager/user_manage_screen.dart';
import 'package:muntum/screens/mypage/common/my_info_edit_screen.dart';
import 'package:muntum/screens/mypage/common/settings_screen.dart';
import 'package:muntum/screens/mypage/common/terms_screen.dart';
import 'package:muntum/screens/mypage/common/version_info_screen.dart';
import 'package:muntum/screens/mypage/curator/curator_application_screen.dart';
import 'package:muntum/screens/onboarding/initial_screen.dart';
import 'package:muntum/services/taste_service.dart';
import 'package:muntum/services/user_service.dart';
import 'package:muntum/stores/auth_state.dart';
import 'package:muntum/stores/user_preference_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<String?> _nicknameFuture;
  late Future<int> _keywordCountFuture;
  late Future<bool> _isLoggedInFuture;
  late Future<bool> _showCuratorWelcomeFuture;
  late Future<String?> _profileImageUrlFuture;
  bool _profileDataLoaded = false;

  @override
  void initState() {
    super.initState();
    UserPreferenceStore.instance.addListener(_reloadProfile);
    _isLoggedInFuture = _loadIsLoggedIn();
    _nicknameFuture = Future<String?>.value();
    _keywordCountFuture = Future<int>.value(0);
    _showCuratorWelcomeFuture = Future<bool>.value(false);
    _profileImageUrlFuture = Future<String?>.value();
  }

  @override
  void dispose() {
    UserPreferenceStore.instance.removeListener(_reloadProfile);
    super.dispose();
  }

  Future<String?> _loadNickname() => TokenStore.instance.readNickname();

  Future<int> _loadKeywordCount() async {
    final result = await TasteService().fetchMyKeywords();
    UserPreferenceStore.instance.updateKeywords(
      result.selectedKeywords.map((keyword) => keyword.name),
    );
    return result.selectedKeywords.length;
  }

  void _reloadProfile() {
    if (!mounted) return;
    setState(() {
      _profileDataLoaded = false;
      _isLoggedInFuture = _loadIsLoggedIn();
    });
  }

  void _loadAuthenticatedProfileData() {
    _profileDataLoaded = true;
    _nicknameFuture = _loadNickname();
    _keywordCountFuture = _loadKeywordCount();
    _showCuratorWelcomeFuture = _loadShouldShowCuratorWelcome();
    _profileImageUrlFuture = _loadProfileImageUrl();
  }

  Future<String?> _loadProfileImageUrl() async {
    final profile = await UserService().fetchProfile();
    await TokenStore.instance.saveProfile(
      userId: profile.userId,
      email: profile.email,
      nickname: profile.nickname,
      role: profile.role,
    );
    return profile.profileImageUrl;
  }

  String get _curatorWelcomePreferenceKey =>
      'curator_welcome_dismissed_${AuthState.instance.userId ?? 'current'}';

  Future<bool> _loadShouldShowCuratorWelcome() async {
    if (!AuthState.instance.isCurator) return false;
    final preferences = await SharedPreferences.getInstance();
    return !(preferences.getBool(_curatorWelcomePreferenceKey) ?? false);
  }

  Future<void> _dismissCuratorWelcome() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_curatorWelcomePreferenceKey, true);
    if (!mounted) return;
    setState(() => _showCuratorWelcomeFuture = Future<bool>.value(false));
  }

  Future<void> _openKeywordScreen() async {
    await pushToScreen(context, const KeywordChangeScreen());
    if (mounted) _reloadProfile();
  }

  Future<void> _openMyInfoScreen() async {
    await pushToScreen(context, const MyInfoEditScreen());
    if (mounted) _reloadProfile();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _isLoggedInFuture,
      initialData: AuthState.instance.isLoggedIn,
      builder: (context, snapshot) {
        final isLoggedIn = snapshot.data ?? false;
        if (isLoggedIn && !_profileDataLoaded) {
          _loadAuthenticatedProfileData();
        }

        return ColoredBox(
          color: AppColors.backgroundNormal,
          child: Column(
            children: [
              SizedBox(height: 50.h),
              PageHeader(
                title: Text(
                  '프로필',
                  style: AppTypography.title2.copyWith(
                    color: AppColors.gray900,
                  ),
                ),
                icon: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => pushToScreen(context, const SettingsScreen()),
                  child: Padding(
                    padding: EdgeInsets.all(4.r),
                    child: SvgPicture.asset(
                      'assets/icons/setting.svg',
                      width: 24.r,
                      height: 24.r,
                      colorFilter: const ColorFilter.mode(
                        AppColors.gray900,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ),
              if (!isLoggedIn)
                const Expanded(child: _GuestProfileContent())
              else
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20.w, 0.h, 20.w, 28.h),
                    child: Column(
                      children: [
                        _ProfileIdentity(
                          nicknameFuture: _nicknameFuture,
                          profileImageUrlFuture: _profileImageUrlFuture,
                        ),
                        if (AuthState.instance.isCurator)
                          FutureBuilder<bool>(
                            future: _showCuratorWelcomeFuture,
                            builder: (context, visibilitySnapshot) {
                              if (visibilitySnapshot.data != true) {
                                return const SizedBox.shrink();
                              }
                              return FutureBuilder<String?>(
                                future: _nicknameFuture,
                                builder: (context, nicknameSnapshot) =>
                                    CuratorWelcomeCard(
                                      nickname:
                                          nicknameSnapshot.data ?? '문화발굴단',
                                      onClose: _dismissCuratorWelcome,
                                      onTapAction: () => pushToScreen(
                                        context,
                                        const WrittenProgramList(),
                                      ),
                                    ),
                              );
                            },
                          ),
                        SizedBox(height: 12.h),
                        _ProfileMenuCard(
                          children: [
                            ProfileMenuItem(
                              text: '내 취향 키워드',
                              showDivider: false,
                              onTap: _openKeywordScreen,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FutureBuilder<int>(
                                    future: _keywordCountFuture,
                                    builder: (context, snapshot) =>
                                        snapshot.connectionState !=
                                            ConnectionState.done
                                        ? SkeletonBlock(
                                            width: 14.w,
                                            height:
                                                AppTypography
                                                    .button2
                                                    .fontSize! *
                                                AppTypography.button2.height!,
                                          )
                                        : Text(
                                            '${snapshot.data ?? 0}',
                                            style: AppTypography.button2
                                                .copyWith(
                                                  color: AppColors.gray900,
                                                ),
                                          ),
                                  ),
                                  SizedBox(width: 8.w),
                                  SvgPicture.asset(
                                    'assets/icons/arrow_right-small.svg',
                                    width: 20.r,
                                    height: 20.r,
                                    colorFilter: const ColorFilter.mode(
                                      AppColors.gray400,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        _ProfileMenuCard(
                          children: [
                            ProfileMenuItem(
                              text: '내 정보 수정',
                              onTap: _openMyInfoScreen,
                            ),
                            ProfileMenuItem(
                              text: '제보하기',
                              onTap: () => pushToScreen(
                                context,
                                const ReportListScreen(),
                              ),
                            ),
                            ProfileMenuItem(
                              text: '공지사항',
                              onTap: () => pushToScreen(
                                context,
                                const AnnouncementScreen(),
                              ),
                            ),
                            ProfileMenuItem(
                              text: '이용약관',
                              onTap: () =>
                                  pushToScreen(context, const TermsScreen()),
                            ),
                            ProfileMenuItem(
                              text: '버전정보',
                              showDivider: false,
                              onTap: () => pushToScreen(
                                context,
                                const VersionInfoScreen(),
                              ),
                            ),
                          ],
                        ),

                        if (AuthState.instance.isAudience) ...[
                          SizedBox(height: 12.h),
                          _ProfileMenuCard(
                            children: [
                              ProfileMenuItem(
                                text: '큐레이터 지원/내역',
                                showDivider: false,
                                onTap: () => pushToScreen(
                                  context,
                                  const CuratorApplicationScreen(),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (AuthState.instance.isAdmin) ...[
                          SizedBox(height: 12.h),
                          const _AdminMenuSection(),
                          SizedBox(height: 12.h),
                          const _AdminCuratorCenterSection(),
                        ],
                        if (AuthState.instance.isCurator) ...[
                          SizedBox(height: 12.h),
                          _CuratorMenuSection(),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileIdentity extends StatelessWidget {
  const _ProfileIdentity({
    required this.nicknameFuture,
    required this.profileImageUrlFuture,
  });

  final Future<String?> nicknameFuture;
  final Future<String?> profileImageUrlFuture;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.h),
      child: Row(
        children: [
          FutureBuilder<String?>(
            future: profileImageUrlFuture,
            builder: (context, snapshot) => ProfileAvatar(
              userId: AuthState.instance.userId,
              imageUrl: snapshot.data,
              role: AuthState.instance.role,
              size: ProfileAvatarSize.large,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: FutureBuilder<String?>(
              future: nicknameFuture,
              builder: (context, snapshot) => Text(
                snapshot.data ?? AuthState.instance.nickname ?? '문화발굴단',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title4.copyWith(color: AppColors.gray900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuCard extends StatelessWidget {
  const _ProfileMenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppBorderRadius.radius_10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _GuestProfileContent extends StatelessWidget {
  const _GuestProfileContent();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              'assets/icons/bottom_sheet/login_light.svg',
              width: 140.w,
              height: 140.w,
            ),
            SizedBox(height: 32.h),
            Text(
              '로그인 후 이용할 수 있어요.',
              textAlign: TextAlign.center,
              style: AppTypography.title4.copyWith(color: AppColors.gray900),
            ),
            SizedBox(height: 8.h),
            Text(
              '내 정보를 관리하고 설정하려면\n로그인이 필요해요!',
              textAlign: TextAlign.center,
              style: AppTypography.body2.copyWith(color: AppColors.gray500),
            ),
            SizedBox(height: 36.h),
            IntrinsicWidth(
              child: ButtonSolid(
                text: '로그인하기',
                textColor: AppColors.white,
                boxColor: AppColors.black,
                padding: EdgeInsets.fromLTRB(20.w, 11.h, 20.w, 10.h),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        const InitialScreen(showBackButton: true),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminMenuSection extends StatelessWidget {
  const _AdminMenuSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProfileMenuCard(
          children: [
            Padding(
              padding: EdgeInsets.only(top: 20.h, bottom: 10.h),
              child: Text(
                '운영 센터',
                style: AppTypography.headline2.copyWith(
                  color: AppColors.gray500,
                ),
              ),
            ),
            ProfileMenuItem(
              text: '프로그램 관리',
              onTap: () => pushToScreen(context, ProgramManageScreen()),
            ),
            ProfileMenuItem(
              text: '키워드 관리',
              onTap: () {
                if (AuthState.instance.isLoggedIn &&
                    AuthState.instance.isAdmin) {
                  pushToScreen(context, const KeywordManageScreen());
                }
              },
            ),
            ProfileMenuItem(
              text: '에디터픽 관리',
              onTap: () =>
                  pushToScreen(context, const EditorPickManageScreen()),
            ),
            ProfileMenuItem(
              text: '사용자 제보 관리',
              onTap: () => pushToScreen(context, ProgramReportManageScreen()),
            ),
            ProfileMenuItem(
              text: '공지사항 관리',
              onTap: () => pushToScreen(context, AnnouncementManageScreen()),
            ),
            ProfileMenuItem(
              text: '사용자 관리',
              showDivider: false,
              onTap: () => pushToScreen(context, UserManageScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

class _AdminCuratorCenterSection extends StatelessWidget {
  const _AdminCuratorCenterSection();

  @override
  Widget build(BuildContext context) {
    return _ProfileMenuCard(
      children: [
        Padding(
          padding: EdgeInsets.only(top: 20.h, bottom: 10.h),
          child: Text(
            '큐레이터 센터',
            style: AppTypography.headline2.copyWith(color: AppColors.gray500),
          ),
        ),
        ProfileMenuItem(
          text: '큐레이션 글 관리',
          onTap: () => pushToScreen(context, const CurationManageScreen()),
        ),
        ProfileMenuItem(
          text: '큐레이터 관리',
          showDivider: false,
          onTap: () =>
              pushToScreen(context, const CuratorApplicationManageScreen()),
        ),
      ],
    );
  }
}

class _CuratorMenuSection extends StatelessWidget {
  const _CuratorMenuSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProfileMenuCard(
          children: [
            Padding(
              padding: EdgeInsets.only(top: 20.h, bottom: 10.h),
              child: Text(
                '큐레이터 라운지',
                style: AppTypography.headline2.copyWith(
                  color: AppColors.gray500,
                ),
              ),
            ),
            ProfileMenuItem(
              text: '내 큐레이션',
              onTap: () => pushToScreen(context, const WrittenProgramList()),
            ),
            ProfileMenuItem(
              text: '새 글 작성하기',
              onTap: () => pushToScreen(context, const CurationWriteScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

Future<T?> pushToScreen<T>(BuildContext context, Widget screen) {
  return Navigator.push<T>(
    context,
    MaterialPageRoute(builder: (context) => screen),
  );
}

Future<bool> _loadIsLoggedIn() async {
  final accessToken = TokenStore.instance.accessToken;
  if (accessToken != null && accessToken.isNotEmpty) return true;
  final refreshToken = await TokenStore.instance.readRefreshToken();
  return refreshToken != null && refreshToken.isNotEmpty;
}
