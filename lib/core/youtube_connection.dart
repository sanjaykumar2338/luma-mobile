import 'api_client.dart';

class YoutubeConnectionStatus {
  const YoutubeConnectionStatus({
    required this.configured,
    required this.connected,
    this.captionAiProcessingEnabled = false,
    this.channelId,
    this.channelTitle,
  });

  final bool configured;
  final bool connected;
  final bool captionAiProcessingEnabled;
  final String? channelId;
  final String? channelTitle;

  factory YoutubeConnectionStatus.fromJson(Map<String, dynamic> json) {
    final channel = json['channel'];
    final details = channel is Map ? channel.cast<String, dynamic>() : null;
    return YoutubeConnectionStatus(
      configured: json['configured'] == true,
      connected: json['connected'] == true,
      captionAiProcessingEnabled: json['caption_ai_processing_enabled'] == true,
      channelId: details?['id']?.toString(),
      channelTitle: details?['title']?.toString(),
    );
  }
}

String? youtubeVideoId(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || !{'https', 'http'}.contains(uri.scheme)) return null;
  final host = uri.host.toLowerCase();
  String? id;
  if (host == 'youtu.be') {
    id = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
  } else if ({
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com'
  }.contains(host)) {
    if (uri.path == '/watch') {
      id = uri.queryParameters['v'];
    } else if (uri.pathSegments.length >= 2 &&
        {'shorts', 'live', 'embed'}.contains(uri.pathSegments.first)) {
      id = uri.pathSegments[1];
    }
  } else if ({'youtube-nocookie.com', 'www.youtube-nocookie.com'}
          .contains(host) &&
      uri.pathSegments.length >= 2 &&
      uri.pathSegments.first == 'embed') {
    id = uri.pathSegments[1];
  }
  return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
}

bool looksLikeYoutubeUrl(String value) {
  final host = Uri.tryParse(value.trim())?.host.toLowerCase() ?? '';
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host == 'youtube-nocookie.com' ||
      host.endsWith('.youtube-nocookie.com');
}

Future<YoutubeConnectionStatus> loadYoutubeConnection(ApiClient api) async {
  final response = await api.request('/youtube/connection', auth: true);
  return YoutubeConnectionStatus.fromJson(response);
}
