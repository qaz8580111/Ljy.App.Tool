import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_site.dart';
import 'package:feature_live/src/domain/entities/live_source_option.dart';
import 'package:feature_live/src/presentation/live_home_controller.dart';
import 'package:feature_live/src/utils/live_error.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

LiveMatch _match(String id, String title) => LiveMatch(
  id: id,
  title: title,
  detailUrl: 'https://agg.example.com/match/$id',
  origin: 'agg.example.com',
);

LiveSourceOption _option(String label, String url) =>
    LiveSourceOption(label: label, url: url);

void main() {
  test('抓取场次成功并记忆站点', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..matches = <LiveMatch>[
        _match('1', '湖人 VS 勇士 09:30'),
        _match('2', '凯尔特人 VS 热火 10:00'),
      ];
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: siteRepository,
      sourceOptionsRepository: FakeSourceOptionsRepository(),
    );

    await controller.fetch('agg.example.com');

    expect(controller.matches, hasLength(2));
    expect(controller.error, isNull);
    expect(controller.currentSite.toString(), 'https://agg.example.com');
    expect(siteRepository.sites.single.url, 'https://agg.example.com');
  });

  test('非法地址不发请求并提示', () async {
    final FakeStreamRepository repository = FakeStreamRepository();
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sourceOptionsRepository: FakeSourceOptionsRepository(),
    );

    await controller.fetch('   ');

    expect(repository.fetchMatchesCalls, 0);
    expect(controller.error, isNotNull);
  });

  test('抓取异常转换为可读文案', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..matchesError = const LiveException('页面请求失败（403）');
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sourceOptionsRepository: FakeSourceOptionsRepository(),
    );

    await controller.fetch('https://agg.example.com');

    expect(controller.error, '页面请求失败（403）');
    expect(controller.matches, isEmpty);
  });

  test('收藏球队关键词过滤场次', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..matches = <LiveMatch>[
        _match('1', '湖人 VS 勇士 09:30'),
        _match('2', '凯尔特人 VS 热火 10:00'),
      ];
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: siteRepository,
      sourceOptionsRepository: FakeSourceOptionsRepository(),
    );

    await controller.fetch('https://agg.example.com');
    await controller.addFavoriteTeam('湖人');
    controller.setOnlyFavorites(true);

    expect(controller.visibleMatches, hasLength(1));
    expect(controller.visibleMatches.single.title, contains('湖人'));

    await controller.removeFavoriteTeam('湖人');
    expect(controller.onlyFavorites, isFalse);
    expect(controller.visibleMatches, hasLength(2));
  });

  test('init 加载直播源下拉并默认选中第一条抓取', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..matches = <LiveMatch>[_match('1', '湖人 VS 勇士 09:30')];
    final FakeSiteRepository siteRepository = FakeSiteRepository()
      ..sites.add(
        const LiveSite(
          url: 'https://wulou-live-migu.com/Live-video/NBA/',
          name: '咪咕',
        ),
      );
    final FakeSourceOptionsRepository optionsRepository =
        FakeSourceOptionsRepository(
          options: <LiveSourceOption>[
            _option('鲸鱼', 'https://jytv01.com/classify/live?type=-1'),
            _option('咪咕', 'https://wulou-live-migu.com/Live-video/NBA/'),
          ],
        );
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: siteRepository,
      sourceOptionsRepository: optionsRepository,
    );

    await controller.init();

    expect(optionsRepository.calls, 1);
    expect(controller.sourceOptions, hasLength(2));
    expect(controller.optionsError, isNull);
    expect(controller.selectedOption?.label, '鲸鱼');
    expect(repository.fetchMatchesCalls, 1);
    expect(
      repository.lastSiteUri.toString(),
      'https://jytv01.com/classify/live?type=-1',
    );
  });

  test('下拉切换直播源后使用对应链接重新抓取', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..matches = <LiveMatch>[_match('1', '湖人 VS 勇士 09:30')];
    final LiveSourceOption first = _option(
      '鲸鱼',
      'https://jytv01.com/classify/live?type=-1',
    );
    final LiveSourceOption second = _option(
      '咪咕',
      'https://wulou-live-migu.com/Live-video/NBA/',
    );
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sourceOptionsRepository: FakeSourceOptionsRepository(
        options: <LiveSourceOption>[first, second],
      ),
    );

    await controller.init();
    expect(controller.selectedOption?.url, first.url);

    await controller.selectSource(second);

    expect(controller.selectedOption?.url, second.url);
    expect(repository.fetchMatchesCalls, 2);
    expect(repository.lastSiteUri.toString(), second.url);
  });

  test('直播源配置加载失败时提示错误，重试成功后恢复下拉', () async {
    final FakeStreamRepository repository = FakeStreamRepository();
    final FakeSourceOptionsRepository optionsRepository =
        FakeSourceOptionsRepository(
          error: const LiveException('直播源配置加载失败，请检查网络后重试'),
        );
    final LiveHomeController controller = LiveHomeController(
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sourceOptionsRepository: optionsRepository,
    );

    await controller.init();

    expect(controller.sourceOptions, isEmpty);
    expect(controller.optionsError, '直播源配置加载失败，请检查网络后重试');
    expect(controller.optionsLoading, isFalse);
    expect(repository.fetchMatchesCalls, 0);

    optionsRepository
      ..error = null
      ..options = <LiveSourceOption>[
        _option('咪咕', 'https://wulou-live-migu.com/Live-video/NBA/'),
      ];
    await controller.loadSourceOptions();

    expect(controller.optionsError, isNull);
    expect(controller.selectedOption?.label, '咪咕');
    expect(repository.fetchMatchesCalls, 1);
  });
}
