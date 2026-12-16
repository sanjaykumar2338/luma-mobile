import 'package:flutter_test/flutter_test.dart';
import 'package:luma_mobile/core/youtube_connection.dart';

void main() {
  test('parses only supported YouTube video links', () {
    expect(youtubeVideoId('https://youtu.be/7RPZ1cDsX5k'), '7RPZ1cDsX5k');
    expect(youtubeVideoId('https://www.youtube.com/watch?v=7RPZ1cDsX5k'),
        '7RPZ1cDsX5k');
    expect(youtubeVideoId('https://youtube.com/shorts/7RPZ1cDsX5k'),
        '7RPZ1cDsX5k');
    expect(youtubeVideoId('https://youtu.be/invalid'), isNull);
    expect(youtubeVideoId('https://example.com/watch?v=7RPZ1cDsX5k'), isNull);
  });

  test('reads the deployed connection contract without tokens', () {
    final connected = YoutubeConnectionStatus.fromJson({
      'configured': true,
      'connected': true,
      'caption_ai_processing_enabled': false,
      'channel': {'id': 'UC123', 'title': 'Sanjay Kumar'},
    });
    expect(connected.connected, isTrue);
    expect(connected.channelTitle, 'Sanjay Kumar');
    expect(connected.captionAiProcessingEnabled, isFalse);
    final disconnected = YoutubeConnectionStatus.fromJson({
      'configured': true,
      'connected': false,
      'channel': null,
    });
    expect(disconnected.connected, isFalse);
    expect(disconnected.channelTitle, isNull);
  });

  test('honors the backend caption AI feature flag', () {
    final enabled = YoutubeConnectionStatus.fromJson({
      'configured': true,
      'connected': true,
      'caption_ai_processing_enabled': true,
    });
    expect(enabled.captionAiProcessingEnabled, isTrue);
  });
}
