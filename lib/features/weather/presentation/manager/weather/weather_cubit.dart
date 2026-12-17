import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/weather/data/model/weather_model.dart';
import 'package:new_coffee/features/weather/data/repositories/weather_repository.dart';

part 'weather_state.dart';

class WeatherCubit extends Cubit<WeatherState> {
  WeatherCubit(this._repository) : super(WeatherInitial());

  final WeatherRepository _repository;
  int _loadGeneration = 0;

  Future<void> load() async {
    final generation = ++_loadGeneration;
    emit(WeatherLoading());
    try {
      final weather = await _repository.getCurrentWeather();
      if (isClosed || generation != _loadGeneration) return;
      emit(WeatherLoaded(weather));
    } catch (_) {
      if (isClosed || generation != _loadGeneration) return;
      emit(WeatherFailure());
    }
  }
}
