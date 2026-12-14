abstract interface class NewsApi {
  Future<List<dynamic>> getBerita();
}

abstract interface class NewsPreviewApi implements NewsApi {
  Future<List<dynamic>> getBeritaPreview();
  Future<Map<String, dynamic>?> getBeritaDetail(String id);
}

class NewsApiPage {
  const NewsApiPage({required this.items, required this.hasMore});

  final List<dynamic> items;
  final bool hasMore;
}

/// Server-side paged browsing. Summaries only; article bodies load on demand.
abstract interface class NewsPageApi implements NewsPreviewApi {
  Future<NewsApiPage> getBeritaPage({
    required String edition,
    String query = '',
    String category = '',
    String region = '',
    DateTime? start,
    DateTime? end,
    int page = 1,
    int perPage = 20,
  });
}
