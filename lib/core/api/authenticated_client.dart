import 'package:dio/dio.dart';

import 'api_config.dart';
import 'session_refresher.dart';

/// The Dio used by API clients that call endpoints needing a login token.
///
/// It does two things those clients would otherwise each have to do:
///
/// 1. **Attaches the token.** Every request gets
///    `Authorization: Bearer <access token>` read from secure storage, so a
///    client never handles the token itself. With nothing saved, the request
///    is refused here instead of being sent and refused by the backend.
/// 2. **Renews it when it has run out.** A 401 is not passed on straight
///    away: the sign-in is refreshed once (see [SessionRefresher]) and the
///    original request is sent again with the new token. The parent sees a
///    slightly slow screen rather than being thrown back to the sign-in page
///    in the middle of what they were doing. If the refresh fails too, the
///    original 401 is passed on and the session has already ended.
///
/// Only one retry is ever made, so a backend that answers 401 to everything
/// cannot put this in a loop.
///
/// Not every client is on this yet: the payment, support and driver clients
/// still attach the token themselves and pass a 401 straight to the screen.
/// They keep working exactly as before; they simply do not get the retry.
class AuthenticatedClient {
  AuthenticatedClient({Dio? dio, SessionRefresher? refresher})
    : _refresher = refresher ?? sessionRefresher,
      dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(onRequest: _attachToken, onError: _refreshAndRetry),
    );
  }

  /// Shown when there is no saved sign-in at all.
  static const signInAgain = 'Please sign in again.';

  /// Marks a request that has already been retried once.
  static const _retriedKey = 'novasys.retried';

  final Dio dio;
  final SessionRefresher _refresher;

  Future<void> _attachToken(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final session = await _refresher.session();
    if (session == null) {
      handler.reject(_noSession(options), true);
      return;
    }
    options.headers['Authorization'] = 'Bearer ${session.token}';
    handler.next(options);
  }

  Future<void> _refreshAndRetry(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final options = error.requestOptions;
    if (error.response?.statusCode != 401 ||
        options.extra[_retriedKey] == true) {
      handler.next(error);
      return;
    }

    final token = await _refresher.refresh();
    if (token == null) {
      // Either the refresh token is gone - the session has ended - or the
      // server could not be reached. Either way the screen sees this 401.
      handler.next(error);
      return;
    }

    options.extra[_retriedKey] = true;
    options.headers['Authorization'] = 'Bearer $token';
    try {
      handler.resolve(await dio.fetch<Object?>(options));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  /// A 401 made here rather than by the backend, so the clients' own error
  /// handling reports "Please sign in again." exactly as it already does.
  DioException _noSession(RequestOptions options) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    error: signInAgain,
    response: Response<Object?>(
      requestOptions: options,
      statusCode: 401,
      data: const {'success': false, 'message': signInAgain},
    ),
  );
}

/// The one client every endpoint on it shares, so a refresh started by one
/// screen is seen by all of them.
final authenticatedClient = AuthenticatedClient();
