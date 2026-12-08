import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/weather/data/model/weather_model.dart';
import 'package:new_coffee/features/weather/data/repositories/weather_repository.dart';
import 'package:new_coffee/features/weather/presentation/manager/weather/weather_cubit.dart';

class _ControlledWeatherRepository implements WeatherRepository {
  final requests = <Completer<WeatherModel>>[];

  @override
  Future<WeatherModel> getCurrentWeather() {
    final request = Completer<WeatherModel>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  test('only the latest overlapping weather read updates state', () async {
    final repository = _ControlledWeatherRepository();
    final cubit = WeatherCubit(repository);
    addTearDown(cubit.close);

    final older = cubit.load();
    final newer = cubit.load();
    const newestWeather = WeatherModel(temperature: 31);
    repository.requests[1].complete(newestWeather);
    await newer;
    repository.requests[0].complete(const WeatherModel(temperature: 4));
    await older;

    expect(cubit.state, isA<WeatherLoaded>());
    expect((cubit.state as WeatherLoaded).weather, newestWeather);
  });

  test(
    'a pending success after close does not emit into a closed Cubit',
    () async {
      final repository = _ControlledWeatherRepository();
      final cubit = WeatherCubit(repository);
      final pending = cubit.load();
      await cubit.close();
      repository.requests.single.complete(const WeatherModel(temperature: 20));

      await expectLater(pending, completes);
    },
  );

  test(
    'a pending failure after close does not emit into a closed Cubit',
    () async {
      final repository = _ControlledWeatherRepository();
      final cubit = WeatherCubit(repository);
      final pending = cubit.load();
      await cubit.close();
      repository.requests.single.completeError(StateError('late failure'));

      await expectLater(pending, completes);
    },
  );
}
