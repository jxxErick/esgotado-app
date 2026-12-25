import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/event_details_api_model.dart';
import 'package:soldout/data/models/showcase_page_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// The events on sale, open to anyone.
class const CatalogApiService({required final ApiHttpClient _http}) {
  /// The events still ahead, the soonest first. The [text] may be a piece of
  /// the title, the place or the city; the [city] has to be the whole name.
  /// Accents and capitals make no difference.
  Future<Result<ShowcasePageApiModel>> showcase({
    String text = '',
    EventCategoryApiModel? category,
    String city = '',
    int page = 0,
    int size = 12,
  }) => _http.get(
    '/api/catalog/events',
    read: ShowcasePageApiModel.fromJson,
    query: {
      if (text.isNotEmpty) 'q': text,
      'category': ?category?.code,
      if (city.isNotEmpty) 'city': city,
      'page': '$page',
      'size': '$size',
    },
  );

  Future<Result<EventDetailsApiModel>> details(String eventId) => _http.get(
    '/api/catalog/events/$eventId',
    read: EventDetailsApiModel.fromJson,
  );
}
