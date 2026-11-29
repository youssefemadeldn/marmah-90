import 'package:dio/dio.dart';

import '../locale_holder.dart';

class LanguageInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = LocaleHolder.code;
    handler.next(options);
  }
}
