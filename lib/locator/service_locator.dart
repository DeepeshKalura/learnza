import 'package:get_it/get_it.dart';
import 'package:learnza/model/app_enums.dart';

import '../service/anna_archieve_service.dart';
import '../service/cloud_functions_service.dart';
import '../service/file_service.dart';
import '../service/firebase_service.dart';
import '../service/internet_connectivity_service.dart';
import '../service/notification_service.dart';
import '../service/presence_service.dart';

/// Compile-time environment selector (`--dart-define=APP_ENV=development`
/// for the local emulator suite). Defaults to production; release builds
/// pass no define, so they always stay production (see also the
/// kDebugMode gate in FirebaseService).
const _appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'production');

void setup(GetIt getIt) {
  getIt.registerLazySingleton<FirebaseService>(
    () => FirebaseService(environment: environmentFromDefine(_appEnv)),
  );

  getIt.registerLazySingleton<AnnasArchieveService>(
    () => AnnasArchieveService(environment: environmentFromDefine(_appEnv)),
  );

  getIt.registerLazySingleton<InternetConnectivityService>(
    () => InternetConnectivityService(),
  );

  getIt.registerLazySingleton<CloudFunctionsService>(
    () => CloudFunctionsService(environment: environmentFromDefine(_appEnv)),
  );

  getIt.registerLazySingleton<FileService>(
    () => FileService(firebaseService: getIt.get<FirebaseService>()),
  );

  getIt.registerLazySingleton<NotificationService>(() => NotificationService());

  getIt.registerLazySingleton<PresenceService>(() => PresenceService());
}
