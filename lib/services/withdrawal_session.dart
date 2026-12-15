import 'package:muntum/api/api_exception.dart';
import 'package:muntum/api/token_store.dart';
import 'package:muntum/stores/program_scrap_store.dart';
import 'package:muntum/stores/user_preference_store.dart';

enum WithdrawalFailureAction { signIn, password, retry }

/// Interprets failures only within the authenticated withdrawal workflow.
class WithdrawalFailure {
  const WithdrawalFailure(this.action, this.message);

  final WithdrawalFailureAction action;
  final String message;

  static Future<WithdrawalFailure> resolve(Object error) async {
    if (error is ApiException && error.code == 'A007') {
      try {
        if (await TokenStore.instance.readRefreshToken() != null) {
          return WithdrawalFailure.fromException(error);
        }
      } catch (_) {
        // An expired session without a readable refresh token needs sign-in.
      }
      return const WithdrawalFailure(
        WithdrawalFailureAction.signIn,
        '로그인이 만료됐어요. 다시 로그인해주세요.',
      );
    }
    return WithdrawalFailure.fromException(error);
  }

  factory WithdrawalFailure.fromException(Object error) {
    if (error is SessionCleanupException) {
      return const WithdrawalFailure(
        WithdrawalFailureAction.signIn,
        '로그인 정보를 다시 확인해야 해요. 다시 로그인해주세요.',
      );
    }
    if (error is ApiException) {
      return switch (error.code) {
        'A006' ||
        'A008' ||
        'A002' ||
        'WITHDRAWN_TOKEN' => const WithdrawalFailure(
          WithdrawalFailureAction.signIn,
          '로그인 정보를 확인할 수 없어요. 다시 로그인해주세요.',
        ),
        'A003' => const WithdrawalFailure(
          WithdrawalFailureAction.password,
          '비밀번호가 일치하지 않아요',
        ),
        'A007' => const WithdrawalFailure(
          WithdrawalFailureAction.retry,
          '로그인 정보를 갱신하지 못했어요. 네트워크를 확인하고 다시 시도해주세요.',
        ),
        'A016' => const WithdrawalFailure(
          WithdrawalFailureAction.retry,
          '가입한 소셜 계정과 일치하지 않아요. 같은 계정으로 다시 인증해주세요.',
        ),
        'A021' || 'A019' => const WithdrawalFailure(
          WithdrawalFailureAction.retry,
          '본인인증 정보를 확인하지 못했어요. 다시 인증해주세요.',
        ),
        _ => WithdrawalFailure(WithdrawalFailureAction.retry, error.message),
      };
    }
    return const WithdrawalFailure(
      WithdrawalFailureAction.retry,
      '탈퇴 처리 결과를 확인하지 못했어요. 다시 로그인해 계정 상태를 확인해주세요.',
    );
  }
}

class WithdrawalSession {
  /// Clears all in-app user state even if a device storage operation fails.
  /// False means storage cleanup remains pending, not that server withdrawal failed.
  static Future<bool> clear() async {
    ProgramScrapStore.instance.clear(notify: false);
    UserPreferenceStore.instance.clear();
    var storageCleaned = true;
    try {
      await TokenStore.instance.clear();
    } on SessionCleanupException {
      storageCleaned = false;
    }
    return storageCleaned;
  }
}
