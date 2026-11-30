import 'dart:math' as math;
import 'dart:typed_data';

class RecordingQuality {
  const RecordingQuality({
    required this.duration,
    required this.sampleRate,
    required this.channels,
    required this.rmsDb,
    required this.peakDb,
  });

  final Duration duration;
  final int sampleRate;
  final int channels;
  final double rmsDb;
  final double peakDb;

  bool get appearsQuiet => rmsDb < -45 || peakDb < -25;
}

RecordingQuality? inspectPcmWav(Uint8List bytes) {
  if (bytes.length < 44 ||
      _text(bytes, 0, 4) != 'RIFF' ||
      _text(bytes, 8, 4) != 'WAVE') {
    return null;
  }
  final data = ByteData.sublistView(bytes);
  int? sampleRate, channels, bitsPerSample, format, dataStart, dataLength;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final size = data.getUint32(offset + 4, Endian.little);
    final next = offset + 8 + size;
    if (next > bytes.length) return null;
    final name = _text(bytes, offset, 4);
    if (name == 'fmt ' && size >= 16) {
      format = data.getUint16(offset + 8, Endian.little);
      channels = data.getUint16(offset + 10, Endian.little);
      sampleRate = data.getUint32(offset + 12, Endian.little);
      bitsPerSample = data.getUint16(offset + 22, Endian.little);
    } else if (name == 'data') {
      dataStart = offset + 8;
      dataLength = size;
    }
    offset = next + (size.isOdd ? 1 : 0);
  }
  if (format != 1 ||
      bitsPerSample != 16 ||
      sampleRate == null ||
      sampleRate == 0 ||
      channels == null ||
      channels == 0 ||
      dataStart == null ||
      dataLength == null ||
      dataLength < 2) {
    return null;
  }
  final samples = dataLength ~/ 2;
  var sumSquares = 0.0;
  var peak = 0;
  for (var i = 0; i < samples; i++) {
    final value = data.getInt16(dataStart + i * 2, Endian.little);
    sumSquares += value * value;
    peak = math.max(peak, value.abs());
  }
  double db(double value) =>
      value <= 0 ? -100 : 20 * math.log(value) / math.ln10;
  return RecordingQuality(
    duration: Duration(
        milliseconds: (1000 * samples / (sampleRate * channels)).round()),
    sampleRate: sampleRate,
    channels: channels,
    rmsDb: db(math.sqrt(sumSquares / samples) / 32768),
    peakDb: db(peak / 32768),
  );
}

String _text(Uint8List bytes, int start, int length) =>
    String.fromCharCodes(bytes.sublist(start, start + length));
