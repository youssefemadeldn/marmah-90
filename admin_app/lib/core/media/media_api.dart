import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:crypto/crypto.dart';

import '../network/api_envelope.dart';
import '../network/api_manager.dart';
import '../network/failure.dart';

/// What the API hands back so the client can upload one file.
class MediaUploadTicket {
  final String uploadUrl;
  final String key;
  final DateTime expiresAt;
  final int maxBytes;

  const MediaUploadTicket({
    required this.uploadUrl,
    required this.key,
    required this.expiresAt,
    required this.maxBytes,
  });

  factory MediaUploadTicket.fromJson(Map<String, dynamic> json) => MediaUploadTicket(
        uploadUrl: json['uploadUrl'] as String,
        key: json['key'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        maxBytes: json['maxBytes'] as int,
      );
}

/// A picture that has been committed and is now published.
class MediaAsset {
  final String id;
  final String url;
  final String surface;
  final int bytes;

  const MediaAsset({required this.id, required this.url, required this.surface, required this.bytes});

  factory MediaAsset.fromJson(Map<String, dynamic> json) => MediaAsset(
        id: json['id'] as String,
        url: json['url'] as String,
        surface: json['surface'] as String,
        bytes: json['bytes'] as int,
      );
}

/// The signed-in account, as far as a photo needs to know: the current photo, if any.
class MyProfile {
  final String? avatarUrl;
  const MyProfile({this.avatarUrl});
  factory MyProfile.fromJson(Map<String, dynamic> json) => MyProfile(avatarUrl: json['avatarUrl'] as String?);
}

/// The media endpoints. Two calls per picture: a ticket, then a commit that publishes what landed.
/// The upload itself never goes through the API, which is the point: a phone on mobile data does not
/// hold an API request open for the length of the transfer.
class MediaApi {
  final ApiManager _api;
  MediaApi(this._api);

  Future<Either<Failure, MediaUploadTicket>> presignClubLogo({
    required String contentType,
    required int bytes,
    required String sha256,
  }) =>
      _api.post<MediaUploadTicket>(
        path: '/admin/club/logo/presign',
        body: {'contentType': contentType, 'bytes': bytes, 'sha256': sha256},
        fromJson: (json) => unwrapServiceResult(
          json,
          (data) => MediaUploadTicket.fromJson(data as Map<String, dynamic>),
        ),
      );

  Future<Either<Failure, MediaAsset>> commitClubLogo(String key) => _api.post<MediaAsset>(
        path: '/admin/club/logo/commit',
        body: {'key': key},
        fromJson: (json) => unwrapServiceResult(json, (data) => MediaAsset.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, MediaUploadTicket>> presignClubCover({
    required String contentType,
    required int bytes,
    required String sha256,
  }) =>
      _api.post<MediaUploadTicket>(
        path: '/admin/club/cover/presign',
        body: {'contentType': contentType, 'bytes': bytes, 'sha256': sha256},
        fromJson: (json) => unwrapServiceResult(
          json,
          (data) => MediaUploadTicket.fromJson(data as Map<String, dynamic>),
        ),
      );

  Future<Either<Failure, MediaAsset>> commitClubCover(String key) => _api.post<MediaAsset>(
        path: '/admin/club/cover/commit',
        body: {'key': key},
        fromJson: (json) => unwrapServiceResult(json, (data) => MediaAsset.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, void>> removeClubCover() =>
      _api.delete<void>(path: '/admin/club/cover', fromJson: (_) => null);

  Future<Either<Failure, MediaUploadTicket>> presignClubGalleryImage({
    required String contentType,
    required int bytes,
    required String sha256,
  }) =>
      _api.post<MediaUploadTicket>(
        path: '/admin/club/gallery/presign',
        body: {'contentType': contentType, 'bytes': bytes, 'sha256': sha256},
        fromJson: (json) => unwrapServiceResult(
          json,
          (data) => MediaUploadTicket.fromJson(data as Map<String, dynamic>),
        ),
      );

  Future<Either<Failure, MediaAsset>> commitClubGalleryImage(String key) => _api.post<MediaAsset>(
        path: '/admin/club/gallery/commit',
        body: {'key': key},
        fromJson: (json) => unwrapServiceResult(json, (data) => MediaAsset.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, void>> removeClubGalleryImage(String assetId) =>
      _api.delete<void>(path: '/admin/club/gallery/$assetId', fromJson: (_) => null);

  Future<Either<Failure, void>> reorderClubGallery(List<String> assetIds) => _api.put<void>(
        path: '/admin/club/gallery/order',
        body: {'assetIds': assetIds},
        fromJson: (_) => null,
      );

  Future<Either<Failure, MyProfile>> myProfile() => _api.get<MyProfile>(
        path: '/me',
        fromJson: (json) => unwrapServiceResult(json, (data) => MyProfile.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, MediaAsset>> commitAvatar(String key) => _api.post<MediaAsset>(
        path: '/me/avatar/commit',
        body: {'key': key},
        fromJson: (json) => unwrapServiceResult(json, (data) => MediaAsset.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, MediaUploadTicket>> presignAvatar({
    required String contentType,
    required int bytes,
    required String sha256,
  }) =>
      _api.post<MediaUploadTicket>(
        path: '/me/avatar/presign',
        body: {'contentType': contentType, 'bytes': bytes, 'sha256': sha256},
        fromJson: (json) => unwrapServiceResult(
          json,
          (data) => MediaUploadTicket.fromJson(data as Map<String, dynamic>),
        ),
      );

  /// Uploads the bytes to the signed URL. A separate client on purpose: the bucket must never see the
  /// app's bearer token, and the bucket is not the API.
  Future<void> putToBucket({
    required String uploadUrl,
    required Uint8List bytes,
    required String contentType,
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(minutes: 2),
    ));
    await dio.put<void>(
      uploadUrl,
      data: Stream.fromIterable([bytes]),
      options: Options(
        headers: {
          Headers.contentTypeHeader: contentType,
          Headers.contentLengthHeader: bytes.length,
        },
      ),
      onSendProgress: onProgress,
      cancelToken: cancelToken,
    );
  }

  static String sha256Of(Uint8List bytes) => sha256.convert(bytes).toString();
}
