import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Utility functions for URL formatting and validation across the app.

/// Normalizes a raw user input URL into a valid web URL or scheme URL.
/// E.g.:
/// - "example.netlify.app" -> "https://example.netlify.app"
/// - "https://example.netlify.app" -> "https://example.netlify.app"
/// - "http://mysite.com" -> "http://mysite.com"
/// - "mailto:test@example.com" -> "mailto:test@example.com"
/// - "   example.com/path?q=1   " -> "https://example.com/path?q=1"
String formatWebsiteUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return '';

  // Check if it already contains a valid scheme (http, https, mailto, etc.)
  final Uri? parsed = Uri.tryParse(trimmed);
  if (parsed != null && parsed.hasScheme) {
    return trimmed;
  }

  // Handle case where user types "http:/" or "https:/" partially or without double slashes
  if (trimmed.toLowerCase().startsWith('http://') ||
      trimmed.toLowerCase().startsWith('https://')) {
    return trimmed;
  }

  // Prepend https:// if no scheme is specified
  return 'https://$trimmed';
}

/// Creates an RFC 6068 compliant mailto [Uri].
///
/// Standard Dart `Uri(scheme: 'mailto', queryParameters: ...)` uses HTML form encoding
/// (`application/x-www-form-urlencoded`), encoding spaces as `+`. Email clients (Gmail, Apple Mail,
/// Outlook, etc.) follow RFC 6068, which expects percent-encoding (`%20` for spaces) and treats `+`
/// as a literal plus sign.
Uri createMailtoUri({
  required String recipient,
  String? subject,
  String? body,
  Map<String, String>? extraParameters,
}) {
  final Map<String, String> params = {};
  if (subject != null && subject.isNotEmpty) {
    params['subject'] = subject;
  }
  if (body != null && body.isNotEmpty) {
    params['body'] = body;
  }
  if (extraParameters != null) {
    params.addAll(extraParameters);
  }

  if (params.isEmpty) {
    return Uri(scheme: 'mailto', path: recipient);
  }

  final String queryString = params.entries
      .map((e) {
        final String key = Uri.encodeComponent(e.key);
        final String value = Uri.encodeComponent(e.value);
        return '$key=$value';
      })
      .join('&');

  return Uri(scheme: 'mailto', path: recipient, query: queryString);
}

/// Parses and standardizes a raw `mailto:` URL string into an RFC 6068 compliant [Uri].
/// Corrects unencoded spaces and HTML form encoded `+` signs in query parameters to `%20`.
Uri parseMailtoUri(String mailtoUrl) {
  final trimmed = mailtoUrl.trim();
  if (!trimmed.toLowerCase().startsWith('mailto:')) {
    return Uri.parse(trimmed);
  }

  final int queryIndex = trimmed.indexOf('?');
  if (queryIndex == -1) {
    return Uri.parse(trimmed);
  }

  final String path = trimmed.substring(0, queryIndex);
  final String queryString = trimmed.substring(queryIndex + 1);

  final List<String> pairs = queryString.split('&');
  final List<String> encodedPairs = [];

  for (final pair in pairs) {
    if (pair.isEmpty) continue;
    final int eqIndex = pair.indexOf('=');
    if (eqIndex == -1) {
      final String decoded = Uri.decodeComponent(pair.replaceAll('+', '%20'));
      encodedPairs.add(Uri.encodeComponent(decoded));
    } else {
      final String rawKey = pair.substring(0, eqIndex);
      final String rawValue = pair.substring(eqIndex + 1);

      final String decodedKey = Uri.decodeComponent(
        rawKey.replaceAll('+', '%20'),
      );
      final String decodedValue = Uri.decodeComponent(
        rawValue.replaceAll('+', '%20'),
      );

      encodedPairs.add(
        '${Uri.encodeComponent(decodedKey)}=${Uri.encodeComponent(decodedValue)}',
      );
    }
  }

  return Uri.parse('$path?${encodedPairs.join('&')}');
}

/// Opens a raw web or mailto URL in an external application.
Future<void> launchSquadURL(String rawUrl) async {
  final String trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return;

  final Uri? uri;
  if (trimmed.toLowerCase().startsWith('mailto:')) {
    uri = parseMailtoUri(trimmed);
  } else {
    final String formatted = formatWebsiteUrl(trimmed);
    uri = formatted.isEmpty ? null : Uri.tryParse(formatted);
  }
  if (uri == null) return;

  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint(
      'SYSLOG: Application Context: Could not launch URL $trimmed: $e',
    );
  }
}
