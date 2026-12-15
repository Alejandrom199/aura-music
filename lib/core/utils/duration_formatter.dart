/// Utilidad para formatear duraciones de tiempo a cadenas legibles (ej: 03:45 o 01:12:30)
class DurationFormatter {
  static String format(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    final minutesStr = minutes.toString().padLeft(2, '0');
    final secondsStr = seconds.toString().padLeft(2, '0');

    if (hours > 0) {
      final hoursStr = hours.toString().padLeft(2, '0');
      return '$hoursStr:$minutesStr:$secondsStr';
    } else {
      return '$minutesStr:$secondsStr';
    }
  }

  static String formatFromMs(int? milliseconds) {
    if (milliseconds == null || milliseconds <= 0) {
      return '00:00';
    }
    return format(Duration(milliseconds: milliseconds));
  }
}
