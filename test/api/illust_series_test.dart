import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/api/web_source.dart';

Map<String, dynamic> _thumb(int id) => {
  'id': '$id',
  'title': 'T$id',
  'illustType': 1,
  'url': 'https://i.pximg.net/$id.jpg',
  'tags': <String>[],
  'userId': '3',
  'userName': 'U',
  'width': 100,
  'height': 140,
  'pageCount': 2,
  'createDate': '2025-01-01T00:00:00+09:00',
};

void main() {
  test('the site: works in the order of the series, not of the cards', () {
    final page = WebPreviewSource().parseSeries(5, 1, {
      'page': {
        'series': [
          {'workId': '30', 'order': 14},
          {'workId': '20', 'order': 13},
          {'workId': '10', 'order': 12},
        ],
        'total': 14,
      },
      'thumbnails': {
        'illust': [_thumb(99), _thumb(10), _thumb(30)],
      },
      'illustSeries': [
        {'id': '4', 'title': 'other'},
        {'id': '5', 'title': '长篇', 'caption': 'c', 'url': 'u', 'total': 14},
      ],
    });
    expect(page.series.title, '长篇');
    expect(page.series.total, 14);
    // 20 is missing among the cards: the others keep their numbers.
    expect(page.items.map((i) => i.id), [30, 10]);
    expect(page.orders, [14, 12]);
    expect(page.next, '2');
  });

  test('the app API', () {
    final page = IllustSeriesPage.fromAppJson({
      'illust_series_detail': {
        'id': 5,
        'title': '长篇',
        'caption': '',
        'cover_image_urls': {'medium': 'u'},
        'series_work_count': 14,
      },
      'illusts': <Object>[],
      'next_url': null,
    });
    expect((page.series.id, page.series.total, page.next), (5, 14, null));
    final n = SeriesNeighbours.fromAppJson({
      'illust_series_detail': {'series_work_count': 14},
      'illust_series_context': {'content_order': 3, 'prev': null, 'next': {}},
    });
    expect((n.order, n.total, n.prev, n.next), (3, 14, null, null));
  });
}
