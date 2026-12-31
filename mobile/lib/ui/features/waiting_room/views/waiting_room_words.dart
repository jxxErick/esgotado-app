extension AwayWords on Duration {
  /// "daqui a uns 16 minutos". The hour beside it is the exact one.
  String get awayWords {
    final minutes = (inSeconds / 60).round();
    return switch (minutes) {
      <= 0 => 'em instantes',
      1 => 'daqui a 1 minuto',
      < 60 => 'daqui a uns $minutes minutos',
      < 90 => 'daqui a cerca de 1 hora',
      _ => 'daqui a umas ${(minutes / 60).round()} horas',
    };
  }
}
