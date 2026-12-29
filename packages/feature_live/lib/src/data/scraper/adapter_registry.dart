import '../../domain/services/match_scraper.dart';

/// 站点适配器注册表：按注册顺序匹配；未命中时返回 null，由调用方回落到通用抓取器。
class AdapterRegistry {
  AdapterRegistry(List<MatchScraper> scrapers)
    : _scrapers = List<MatchScraper>.unmodifiable(scrapers);

  final List<MatchScraper> _scrapers;

  MatchScraper? resolve(Uri siteUri) {
    for (final MatchScraper scraper in _scrapers) {
      if (scraper.supports(siteUri)) return scraper;
    }
    return null;
  }
}
