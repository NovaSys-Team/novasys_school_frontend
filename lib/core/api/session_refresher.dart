import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/auth/services/auth_api.dart';
import '../../features/auth/services/token_store.dart';

/// Renews the saved sign-in when its access token has run out.
///
/// The access token lasts 24 hours, so a parent who comes back the next day,
/// or who leaves the app open long enough, has one the backend will refuse.
/// This swaps the saved refresh token for a fresh pair, which keeps them
/// signed in for up to 30 days without typing their password again.
///
/// **One refresh at a time.** Several screens can be loading at once, so
/// several calls can get a 401 in the same moment. They all end up here, and
/// everyone who arrives while a refresh is already running waits for that
/// one's answer instead of starting another. Without this, the first refresh
/// would rotate the token and the rest would arrive holding the one it just
/// replaced, which the backend treats as a sign that the token has been
/// copied - and it would end every session for the account.
class SessionRefresher {
  SessionRefresher({AuthApi? authApi, TokenStore? tokenStore})
    : _authApi = authApi ?? AuthApi(),
      _tokenStore = tokenStore ?? TokenStore();

  AuthApi _authApi;
  TokenStore _tokenStore;

  /// Lets tests use a stand-in backend.
  @visibleForTesting
  set authApi(AuthApi value) => _authApi = value;

  /// Lets tests keep the saved tokens in memory.
  @visibleForTesting
  set tokenStore(TokenStore value) => _tokenStore = value;

  /// Called with the new access token after a successful refresh, so the
  /// session held in memory can follow what is now in storage.
  void Function(String token)? onRefreshed;

  /// Called when the refresh token itself is refused or missing: the saved
  /// sign-in has already been deleted and the parent must sign in again.
  Future<void> Function()? onSignedOut;

  /// The refresh in progress, or null when none is running.
  Future<String?>? _inFlight;

  /// How many times the backend was actually asked to refresh. Lets a test
  /// prove that calls arriving together share one refresh.
  @visibleForTesting
  int refreshCalls = 0;

  /// The saved sign-in, or null when there is none.
  Future<StoredSession?> session() => _tokenStore.read();

  /// The new access token, or null when the sign-in could not be renewed.
  ///
  /// Returning null for a refused refresh token means the session is already
  /// gone: the saved tokens have been deleted and [onSignedOut] has run.
  /// Returning null because the server could not be reached leaves the saved
  /// sign-in alone, so it can be tried again later.
  Future<String?> refresh() => _inFlight ??= _refresh()
      .whenComplete(() => _inFlight = null);

  Future<String?> _refresh() async {
    final StoredSession? saved;
    try {
      saved = await _tokenStore.read();
    } on Exception catch (error) {
      debugPrint('Could not read the saved sign-in: $error');
      return null;
    }

    if (saved == null || !saved.canRefreshAt(DateTime.now())) {
      // Nothing to renew with: an old sign-in from before refresh tokens, or
      // one whose refresh token has itself run out.
      await endSession();
      return null;
    }

    refreshCalls++;
    final TokenPair pair;
    try {
      pair = await _authApi.refresh(saved.refreshToken!);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        // The backend refused the refresh token: revoked, expired, or used
        // from two places. Nothing can be done but sign in again.
        await endSession();
        return null;
      }
      // No reply, or a server problem. Keep the saved sign-in: the access
      // token may be refused for now, but the session is not over.
      debugPrint('Could not refresh the sign-in: ${error.message}');
      return null;
    }

    if (!pair.isUsable) {
      debugPrint('The server sent an incomplete refresh reply.');
      return null;
    }

    await _save(pair);
    onRefreshed?.call(pair.token);
    return pair.token;
  }

  /// Saving is best effort, exactly as it is after signing in. If secure
  /// storage fails, this run still works with the token in memory.
  Future<void> _save(TokenPair pair) async {
    try {
      await _tokenStore.save(
        token: pair.token,
        expiresAt: pair.expiresAt,
        refreshToken: pair.refreshToken,
        refreshExpiresAt: pair.refreshExpiresAt,
      );
    } on Exception catch (error) {
      debugPrint('Could not save the refreshed sign-in: $error');
    }
  }

  /// Deletes the saved sign-in and tells the app the parent is signed out.
  Future<void> endSession() async {
    try {
      await _tokenStore.clear();
    } on Exception catch (error) {
      debugPrint('Could not delete the saved sign-in: $error');
    }
    await onSignedOut?.call();
  }
}

/// The one refresher the whole app shares, so there is a single place that
/// knows whether a refresh is already running.
final sessionRefresher = SessionRefresher();
