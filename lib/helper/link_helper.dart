import 'dart:async';

import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Matches http(s) URLs and bare www. links inside chat messages.
final RegExp chatUrlRegex = RegExp(
  r'((https?:\/\/)|(www\.))[^\s]+',
  caseSensitive: false,
);

/// Cleans trailing punctuation and ensures an http/https scheme.
String normalizeChatUrl(String rawUrl) {
  var cleaned = rawUrl.trim();
  while (
      cleaned.isNotEmpty && '.,;:!?)]}'.contains(cleaned[cleaned.length - 1])) {
    cleaned = cleaned.substring(0, cleaned.length - 1);
  }
  if (cleaned.isEmpty) return '';
  if (!cleaned.toLowerCase().startsWith('http://') &&
      !cleaned.toLowerCase().startsWith('https://')) {
    cleaned = 'https://$cleaned';
  }
  return cleaned;
}

/// Normalizes a tapped URL and opens it safely in the device's default browser.
Future<void> openChatLink(String rawUrl, {BuildContext? context}) async {
  final cleaned = normalizeChatUrl(rawUrl);
  if (cleaned.isEmpty) return;

  final uri = Uri.tryParse(cleaned);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return;
  }

  try {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
  } catch (_) {
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
  }
}

/// Parsed Open Graph / HTML metadata for a shared link preview card.
class LinkPreviewMeta {
  final String url;
  final String domain;
  final String title;
  final String description;
  final String? imageUrl;

  const LinkPreviewMeta({
    required this.url,
    required this.domain,
    required this.title,
    required this.description,
    this.imageUrl,
  });
}

final Map<String, LinkPreviewMeta?> _linkMetaCache = {};
final Map<String, Future<LinkPreviewMeta?>> _linkMetaInFlight = {};

String _decodeHtmlEntities(String input) {
  return input
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String? _extractMetaContent(String html, List<String> keys) {
  for (final key in keys) {
    final p1 = RegExp(
      '<meta[^>]+(?:property|name)=["\']${RegExp.escape(key)}["\'][^>]+content=["\']([^"\']+)["\']',
      caseSensitive: false,
    ).firstMatch(html);
    if (p1 != null && (p1.group(1)?.trim().isNotEmpty ?? false)) {
      return _decodeHtmlEntities(p1.group(1)!);
    }
    final p2 = RegExp(
      '<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:property|name)=["\']${RegExp.escape(key)}["\']',
      caseSensitive: false,
    ).firstMatch(html);
    if (p2 != null && (p2.group(1)?.trim().isNotEmpty ?? false)) {
      return _decodeHtmlEntities(p2.group(1)!);
    }
  }
  return null;
}

/// Fetches Open Graph title, description & thumbnail for a link with caching.
Future<LinkPreviewMeta?> fetchLinkPreviewMeta(String rawUrl) {
  final normalized = normalizeChatUrl(rawUrl);
  if (normalized.isEmpty) return Future.value(null);
  if (_linkMetaCache.containsKey(normalized)) {
    return Future.value(_linkMetaCache[normalized]);
  }
  return _linkMetaInFlight.putIfAbsent(normalized, () async {
    try {
      final uri = Uri.tryParse(normalized);
      if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
        _linkMetaCache[normalized] = null;
        return null;
      }

      final domain = uri.host.replaceFirst(RegExp(r'^www\.'), '');
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent':
              'Mozilla/5.0 (compatible; ChatAppPreview/1.0; +https://example.com)',
          'Accept': 'text/html,application/xhtml+xml',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final fallback = LinkPreviewMeta(
          url: normalized,
          domain: domain,
          title: domain,
          description: 'Tap to open link in browser',
        );
        _linkMetaCache[normalized] = fallback;
        return fallback;
      }

      final body = response.body.length > 200000
          ? response.body.substring(0, 200000)
          : response.body;

      var title = _extractMetaContent(
        body,
        const ['og:title', 'twitter:title'],
      );
      if (title == null || title.isEmpty) {
        final tMatch = RegExp(
          r'<title[^>]*>(.*?)</title>',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(body);
        if (tMatch != null) {
          title = _decodeHtmlEntities(tMatch.group(1) ?? '');
        }
      }

      final description = _extractMetaContent(
            body,
            const ['og:description', 'twitter:description', 'description'],
          ) ??
          'Tap to open link in browser';

      var imageUrl = _extractMetaContent(
        body,
        const ['og:image', 'twitter:image', 'twitter:image:src'],
      );
      if (imageUrl != null && imageUrl.isNotEmpty) {
        if (imageUrl.startsWith('//')) {
          imageUrl = '${uri.scheme}:$imageUrl';
        } else if (!imageUrl.startsWith('http://') &&
            !imageUrl.startsWith('https://')) {
          imageUrl = uri.resolve(imageUrl).toString();
        }
      }

      final meta = LinkPreviewMeta(
        url: normalized,
        domain: domain,
        title: (title != null && title.isNotEmpty) ? title : domain,
        description: description,
        imageUrl: imageUrl,
      );
      _linkMetaCache[normalized] = meta;
      return meta;
    } catch (_) {
      final uri = Uri.tryParse(normalized);
      final domain =
          (uri?.host ?? normalized).replaceFirst(RegExp(r'^www\.'), '');
      final fallback = LinkPreviewMeta(
        url: normalized,
        domain: domain,
        title: domain,
        description: 'Tap to open link in browser',
      );
      _linkMetaCache[normalized] = fallback;
      return fallback;
    } finally {
      _linkMetaInFlight.remove(normalized);
    }
  });
}

/// Rich Obsidian Gold & Emerald preview card showing what is inside a link.
class ChatLinkPreviewCard extends StatefulWidget {
  final String url;
  final bool compact;

  const ChatLinkPreviewCard({
    super.key,
    required this.url,
    this.compact = false,
  });

  @override
  State<ChatLinkPreviewCard> createState() => _ChatLinkPreviewCardState();
}

class _ChatLinkPreviewCardState extends State<ChatLinkPreviewCard> {
  late Future<LinkPreviewMeta?> _future;

  @override
  void initState() {
    super.initState();
    _future = fetchLinkPreviewMeta(widget.url);
  }

  @override
  void didUpdateWidget(covariant ChatLinkPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _future = fetchLinkPreviewMeta(widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldOf(context);
    final accent = AppColors.accentOf(context);

    return FutureBuilder<LinkPreviewMeta?>(
      future: _future,
      builder: (context, snapshot) {
        final meta = snapshot.data;
        final uri = Uri.tryParse(normalizeChatUrl(widget.url));
        final fallbackDomain =
            (uri?.host ?? widget.url).replaceFirst(RegExp(r'^www\.'), '');

        final title = meta?.title ?? fallbackDomain;
        final description = meta?.description ??
            (snapshot.connectionState == ConnectionState.waiting
                ? 'Loading preview...'
                : 'Tap to open link');
        final imageUrl = meta?.imageUrl;
        final domain = meta?.domain ?? fallbackDomain;

        return Material(
          color: AppColors.surfaceOf(context).withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(context.responsiveSize(14)),
          child: InkWell(
            borderRadius: BorderRadius.circular(context.responsiveSize(14)),
            onTap: () => openChatLink(widget.url, context: context),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.responsiveSize(14)),
                border: Border.all(
                  color: gold.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.compact &&
                      imageUrl != null &&
                      imageUrl.isNotEmpty)
                    Image.network(
                      imageUrl,
                      height: context.responsiveSize(128),
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  Padding(
                    padding: EdgeInsets.all(context.responsiveSize(10)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.language_rounded,
                              size: context.responsiveSize(13),
                              color: gold,
                            ),
                            SizedBox(width: context.responsiveSize(5)),
                            Expanded(
                              child: Text(
                                domain,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: gold,
                                  fontSize: context.responsiveFontSize(10.5),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.open_in_new_rounded,
                              size: context.responsiveSize(13),
                              color: accent,
                            ),
                          ],
                        ),
                        SizedBox(height: context.responsiveSize(4)),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimaryOf(context),
                            fontSize: context.responsiveFontSize(13),
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          SizedBox(height: context.responsiveSize(3)),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondaryOf(context),
                              fontSize: context.responsiveFontSize(11.5),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Builds a [Text.rich] widget where every detected URL is underlined and tappable,
/// and optionally shows a rich [ChatLinkPreviewCard] underneath.
Widget buildLinkifiedText({
  required String text,
  required TextStyle style,
  required Color linkColor,
  BuildContext? context,
  bool showPreview = true,
}) {
  final matches = chatUrlRegex.allMatches(text).toList();
  if (matches.isEmpty) {
    return Text(text, style: style);
  }

  final spans = <InlineSpan>[];
  var cursor = 0;

  for (final match in matches) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final urlText = match.group(0)!;
    spans.add(
      TextSpan(
        text: urlText,
        style: style.copyWith(
          color: linkColor,
          decoration: TextDecoration.underline,
          decorationColor: linkColor,
          fontWeight: FontWeight.w700,
        ),
        recognizer: TapGestureRecognizer()
          ..onTap = () => openChatLink(urlText, context: context),
      ),
    );
    cursor = match.end;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }

  final textWidget = Text.rich(
    TextSpan(style: style, children: spans),
  );

  if (!showPreview) return textWidget;

  final firstUrl = matches.first.group(0)!;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      textWidget,
      const SizedBox(height: 8),
      ChatLinkPreviewCard(url: firstUrl),
    ],
  );
}
