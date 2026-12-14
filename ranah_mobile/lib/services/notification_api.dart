abstract interface class NotificationApi {
  Future<NotificationApiFeed> getNotifications();
}

abstract interface class WeatherForecastApi {
  Future<List<dynamic>> getWeatherAreas();
  Future<Map<String, dynamic>> getWeatherForecast(String adm4);
}

class NotificationApiFeed {
  const NotificationApiFeed({
    required this.items,
    this.sourceUpdatedAt,
    this.sourceStatuses = const <String, NotificationSourceState>{},
  });

  final List<dynamic> items;
  final DateTime? sourceUpdatedAt;
  final Map<String, NotificationSourceState> sourceStatuses;
}

class NotificationSourceState {
  const NotificationSourceState({required this.status, this.lastSuccessAt});

  final String status;
  final DateTime? lastSuccessAt;
}
