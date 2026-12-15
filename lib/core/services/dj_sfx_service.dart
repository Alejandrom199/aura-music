import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

enum DjSfxType { airhorn, scratch, drop }

abstract class IDjSfxService {
  Future<void> playSfx(DjSfxType type);
  void dispose();
}

class DjSfxService implements IDjSfxService {
  final AudioPlayer _sfxPlayer;
  final Map<DjSfxType, Uint8List> _cache = {};

  DjSfxService({AudioPlayer? player}) : _sfxPlayer = player ?? AudioPlayer();

  @override
  Future<void> playSfx(DjSfxType type) async {
    try {
      final wavBytes = _getOrCreateWav(type);
      await _sfxPlayer.stop();
      await _sfxPlayer.play(BytesSource(wavBytes));
    } catch (_) {
      // Ignorar errores en plataformas sin soporte de audio
    }
  }

  Uint8List _getOrCreateWav(DjSfxType type) {
    if (_cache.containsKey(type)) {
      return _cache[type]!;
    }
    final bytes = switch (type) {
      DjSfxType.airhorn => generateAirhornWav(),
      DjSfxType.scratch => generateScratchWav(),
      DjSfxType.drop => generateDropWav(),
    };
    _cache[type] = bytes;
    return bytes;
  }

  @override
  void dispose() {
    _sfxPlayer.dispose();
  }

  /// Genera un buffer WAV PCM 16-bit Mono a 22050 Hz.
  static Uint8List buildWavHeader(int dataSize, {int sampleRate = 22050}) {
    final header = ByteData(44);
    // RIFF header
    header.setUint8(0, 0x52); // 'R'
    header.setUint8(1, 0x49); // 'I'
    header.setUint8(2, 0x46); // 'F'
    header.setUint8(3, 0x46); // 'F'
    header.setUint32(4, 36 + dataSize, Endian.little);
    header.setUint8(8, 0x57); // 'W'
    header.setUint8(9, 0x41); // 'A'
    header.setUint8(10, 0x56); // 'V'
    header.setUint8(11, 0x45); // 'E'

    // fmt subchunk
    header.setUint8(12, 0x66); // 'f'
    header.setUint8(13, 0x6D); // 'm'
    header.setUint8(14, 0x74); // 't'
    header.setUint8(15, 0x20); // ' '
    header.setUint32(16, 16, Endian.little); // Subchunk1Size (16 for PCM)
    header.setUint16(20, 1, Endian.little); // AudioFormat (1 = PCM)
    header.setUint16(22, 1, Endian.little); // NumChannels (1 = Mono)
    header.setUint32(24, sampleRate, Endian.little); // SampleRate
    header.setUint32(
      28,
      sampleRate * 2,
      Endian.little,
    ); // ByteRate (SampleRate * 1 * 2)
    header.setUint16(32, 2, Endian.little); // BlockAlign (1 * 16/8 = 2)
    header.setUint16(34, 16, Endian.little); // BitsPerSample (16)

    // data subchunk
    header.setUint8(36, 0x64); // 'd'
    header.setUint8(37, 0x61); // 'a'
    header.setUint8(38, 0x74); // 't'
    header.setUint8(39, 0x61); // 'a'
    header.setUint32(40, dataSize, Endian.little);

    return header.buffer.asUint8List();
  }

  /// Efecto icónico DJ Airhorn (bip-bip-bip-beeeeeep)
  static Uint8List generateAirhornWav() {
    const sampleRate = 22050;
    // Secuencia de notas: Eb5 (622Hz), Eb5, Bb4 (466Hz), Eb5 (blast)
    final notes = [
      (622.25, 0.08, 0.03), // Freq, play duration, gap
      (622.25, 0.08, 0.03),
      (466.16, 0.09, 0.03),
      (622.25, 0.40, 0.05),
    ];

    int totalSamples = 0;
    for (final note in notes) {
      totalSamples += ((note.$2 + note.$3) * sampleRate).toInt();
    }

    final dataSize = totalSamples * 2;
    final wavBytes = Uint8List(44 + dataSize);
    wavBytes.setRange(0, 44, buildWavHeader(dataSize, sampleRate: sampleRate));

    final pcmData = ByteData.view(wavBytes.buffer, 44, dataSize);
    int sampleIndex = 0;

    for (final (freq, duration, gap) in notes) {
      final playSamples = (duration * sampleRate).toInt();
      final gapSamples = (gap * sampleRate).toInt();

      for (int i = 0; i < playSamples; i++) {
        final t = i / sampleRate;
        // Mezcla de onda cuadrada con diente de sierra para dar timbre metálico de bocina
        final fundamental = math.sin(2 * math.pi * freq * t);
        final harmonic2 = 0.5 * math.sin(4 * math.pi * freq * t);
        final harmonic3 = 0.25 * math.sin(6 * math.pi * freq * t);
        final raw = (fundamental + harmonic2 + harmonic3) / 1.75;

        // Envolvente de volumen (ataque rápido y decaimiento suave)
        final attack = (i / (0.01 * sampleRate)).clamp(0.0, 1.0);
        final decay = (1.0 - (i / playSamples)).clamp(0.15, 1.0);
        final envelope = attack * decay;

        final sampleVal = (raw * envelope * 24000).clamp(-32000, 32000).toInt();
        pcmData.setInt16(sampleIndex * 2, sampleVal, Endian.little);
        sampleIndex++;
      }

      for (int i = 0; i < gapSamples; i++) {
        pcmData.setInt16(sampleIndex * 2, 0, Endian.little);
        sampleIndex++;
      }
    }

    return wavBytes;
  }

  /// Efecto de vinilo rascando (DJ Scratch doble)
  static Uint8List generateScratchWav() {
    const sampleRate = 22050;
    const duration = 0.38;
    final totalSamples = (duration * sampleRate).toInt();
    final dataSize = totalSamples * 2;
    final wavBytes = Uint8List(44 + dataSize);
    wavBytes.setRange(0, 44, buildWavHeader(dataSize, sampleRate: sampleRate));

    final pcmData = ByteData.view(wavBytes.buffer, 44, dataSize);
    final rnd = math.Random(42);

    for (int i = 0; i < totalSamples; i++) {
      final progress = i / totalSamples;
      // Barrido de ida y vuelta: sube a 1600Hz y baja, luego sube a 2200Hz y frena
      double currentFreq;
      if (progress < 0.45) {
        final p = progress / 0.45;
        currentFreq = 300 + 1500 * math.sin(p * math.pi);
      } else {
        final p = (progress - 0.45) / 0.55;
        currentFreq = 400 + 2000 * math.sin(p * math.pi);
      }

      final t = i / sampleRate;
      final tone = math.sin(2 * math.pi * currentFreq * t);
      final noise =
          (rnd.nextDouble() * 2 - 1) * 0.35; // Ruido de fricción de la púa
      final mixed = (tone * 0.75 + noise * 0.25);

      final envelope = (math.sin(progress * math.pi)).clamp(0.0, 1.0);
      final sampleVal = (mixed * envelope * 22000).clamp(-32000, 32000).toInt();
      pcmData.setInt16(i * 2, sampleVal, Endian.little);
    }

    return wavBytes;
  }

  /// Efecto Sub-Bass 808 Drop (impacto grave profundo de discoteca)
  static Uint8List generateDropWav() {
    const sampleRate = 22050;
    const duration = 0.65;
    final totalSamples = (duration * sampleRate).toInt();
    final dataSize = totalSamples * 2;
    final wavBytes = Uint8List(44 + dataSize);
    wavBytes.setRange(0, 44, buildWavHeader(dataSize, sampleRate: sampleRate));

    final pcmData = ByteData.view(wavBytes.buffer, 44, dataSize);

    for (int i = 0; i < totalSamples; i++) {
      final progress = i / totalSamples;
      // Caída exponencial de frecuencia de 130Hz a 38Hz
      final freq = 38 + 92 * math.exp(-progress * 4.5);
      final t = i / sampleRate;
      final tone = math.sin(2 * math.pi * freq * t);

      // Decaimiento natural suave
      final envelope = math.exp(-progress * 3.2);
      final sampleVal = (tone * envelope * 28000).clamp(-32000, 32000).toInt();
      pcmData.setInt16(i * 2, sampleVal, Endian.little);
    }

    return wavBytes;
  }
}
