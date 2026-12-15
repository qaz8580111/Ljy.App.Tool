import 'package:flutter_html/flutter_html.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// 只读 HTML 正文渲染，用于详情页展示；编辑能力只在独立的编辑页提供。
class BlogHtmlView extends StatelessWidget {
  const BlogHtmlView({
    super.key,
    required this.html,
    this.emptyText = '暂无正文',
  });

  final String html;
  final String emptyText;

  static const Color _textColor = Color(0xFF1F2329);
  static const Color _mutedColor = Color(0xFF5A5A60);
  static const Color _accent = Color(0xFF2F6BFF);
  static const Color _codeBackground = Color(0xFFF3F4F6);

  @override
  Widget build(BuildContext context) {
    if (html.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            emptyText,
            style: const TextStyle(fontSize: 14, color: Color(0xFF9AA0A6)),
          ),
        ),
      );
    }

    return Html(
      data: html,
      onLinkTap: (String? url, Map<String, String> attributes, element) {
        if (url == null || url.isEmpty) return;
        _openLink(url);
      },
      style: <String, Style>{
        'body': Style(
          margin: Margins.zero,
          padding: HtmlPaddings.zero,
          color: _textColor,
          fontSize: FontSize(15),
          lineHeight: LineHeight(1.75),
        ),
        'p': Style(margin: Margins.zero, padding: HtmlPaddings.zero),
        'h1': Style(fontSize: FontSize(22), fontWeight: FontWeight.w700),
        'h2': Style(fontSize: FontSize(19), fontWeight: FontWeight.w700),
        'h3': Style(fontSize: FontSize(17), fontWeight: FontWeight.w600),
        'h4': Style(fontSize: FontSize(16), fontWeight: FontWeight.w600),
        'h5': Style(fontSize: FontSize(15), fontWeight: FontWeight.w600),
        'h6': Style(fontSize: FontSize(14), fontWeight: FontWeight.w600),
        'blockquote': Style(
          color: _mutedColor,
          backgroundColor: const Color(0xFFF7F8FA),
          border: const Border(
            left: BorderSide(color: _accent, width: 3),
          ),
        ),
        'code': Style(
          backgroundColor: _codeBackground,
          color: const Color(0xFFB4420B),
          fontFamily: 'monospace',
          fontSize: FontSize(13),
        ),
        'pre': Style(
          backgroundColor: _codeBackground,
          color: _textColor,
          fontFamily: 'monospace',
          fontSize: FontSize(13),
          lineHeight: LineHeight(1.5),
        ),
        'a': Style(color: _accent, textDecoration: TextDecoration.underline),
      },
    );
  }

  Future<void> _openLink(String url) async {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
