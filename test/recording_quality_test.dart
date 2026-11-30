import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:luma_mobile/core/recording_quality.dart';

Uint8List wavSamples(int amplitude) {
  const sampleRate = 16000;
  final bytes = Uint8List(44 + sampleRate * 2);
  final data = ByteData.sublistView(bytes);
  void tag(int offset, String value) =>
      bytes.setRange(offset, offset + value.length, value.codeUnits);
  tag(0, 'RIFF');
  data.setUint32(4, bytes.length - 8, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, sampleRate * 2, Endian.little);
  for (var i = 0; i < sampleRate; i++) {
    data.setInt16(44 + i * 2, (amplitude * math.sin(i * math.pi / 8)).round(),
        Endian.little);
  }
  return bytes;
}

void main() {
  test('flags silent PCM and measures duration', () {
    final quality = inspectPcmWav(wavSamples(0))!;
    expect(quality.duration, const Duration(seconds: 1));
    expect(quality.sampleRate, 16000);
    expect(quality.channels, 1);
    expect(quality.appearsQuiet, isTrue);
    expect(quality.peakDb, -100);
  });

  test('allows clearly audible PCM without changing gain', () {
    final quality = inspectPcmWav(wavSamples(12000))!;
    expect(quality.appearsQuiet, isFalse);
    expect(quality.peakDb, greaterThan(-10));
    expect(quality.rmsDb, greaterThan(-15));
  });

  test('does not guess quality for unsupported audio', () {
    expect(inspectPcmWav(Uint8List(44)), isNull);
  });
}
