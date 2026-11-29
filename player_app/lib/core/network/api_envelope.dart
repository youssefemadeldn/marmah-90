class PagedData<T> {
  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  const PagedData({required this.items, required this.page, required this.pageSize, required this.total});

  bool get hasMore => page * pageSize < total;
}

Map<String, dynamic> _asObject(Object? json) {
  if (json is! Map<String, dynamic>) throw const FormatException('Response is not a JSON object');
  return json;
}

T unwrapServiceResult<T>(Object? json, T Function(Object? data) fromJson) {
  final body = _asObject(json);
  final data = body['data'];
  if (data == null) throw const FormatException('Response has no data');
  return fromJson(data);
}

PagedData<T> unwrapPaged<T>(Object? json, T Function(Map<String, dynamic> item) itemFromJson) {
  final body = _asObject(json);
  final data = body['data'];
  final meta = body['meta'];
  if (data is! List || meta is! Map<String, dynamic>) throw const FormatException('Malformed paged response');
  return PagedData(
    items: data.map((e) => itemFromJson(e as Map<String, dynamic>)).toList(),
    page: meta['page'] as int,
    pageSize: meta['pageSize'] as int,
    total: meta['total'] as int,
  );
}

List<T> unwrapList<T>(Object? json, T Function(Map<String, dynamic> item) itemFromJson) =>
    unwrapServiceResult(json, (data) => (data as List).map((e) => itemFromJson(e as Map<String, dynamic>)).toList());
