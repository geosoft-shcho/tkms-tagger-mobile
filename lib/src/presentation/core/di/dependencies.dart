import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../../../data/datasources/remote/mock_server.dart';
import '../../../data/datasources/remote/upload_client.dart';
import '../../../data/repositories/asset_repository_impl.dart';
import '../../../data/repositories/auth_repository_impl.dart';
import '../../../data/repositories/file_import_repository_impl.dart';
import '../../../data/repositories/interview_repository_impl.dart';
import '../../../data/repositories/media_repository_impl.dart';
import '../../../data/repositories/network_repository_impl.dart';
import '../../../data/repositories/settings_repository_impl.dart';
import '../../../data/repositories/transcription_repository_impl.dart';
import '../../../data/repositories/transfer_repository_impl.dart';
import '../../../domain/repositories/asset_repository.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/repositories/file_import_repository.dart';
import '../../../domain/repositories/interview_repository.dart';
import '../../../domain/repositories/media_repository.dart';
import '../../../domain/repositories/network_repository.dart';
import '../../../domain/repositories/settings_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../../domain/repositories/transfer_repository.dart';
import '../../../domain/use_cases/auth_use_cases.dart';
import '../../../domain/use_cases/browse_use_cases.dart';
import '../../../domain/use_cases/file_import_use_cases.dart';
import '../../../domain/use_cases/interview_use_cases.dart';
import '../../../domain/use_cases/network_use_cases.dart';
import '../../../domain/use_cases/session_use_cases.dart';
import '../../../domain/use_cases/transfer_use_cases.dart';
import '../../app_view_model.dart';
import '../../navigation/app_coordinator.dart';
import '../media/answer_recorder.dart';
import '../media/media_player.dart';
import '../media/microphone.dart';

final GetIt locator = GetIt.instance;

/// 서버와 기기 저장소. 테스트는 이 함수 대신 가짜 저장소를 등록한다.
void registerRepositories({required Directory root, required String baseUrl}) {
  final server = MockServer(NetworkRepositoryImpl.checkConnected);
  final interviewRepository = InterviewRepositoryImpl(root);
  final uploadClient = kIsWeb ? WebUploadClient(root) : BackgroundUploadClient();
  locator
    ..registerSingleton<AuthRepository>(AuthRepositoryImpl(server))
    ..registerSingleton<SettingsRepository>(SettingsRepositoryImpl())
    ..registerSingleton<NetworkRepository>(NetworkRepositoryImpl(baseUrl))
    ..registerSingleton<TranscriptionRepository>(TranscriptionRepositoryImpl(server))
    ..registerSingleton<InterviewRepository>(interviewRepository)
    ..registerSingleton<MediaRepository>(MediaRepositoryImpl(server, interviewRepository, baseUrl))
    ..registerSingleton<TransferRepository>(TransferRepositoryImpl(root, baseUrl, uploadClient))
    ..registerSingleton<FileImportRepository>(FileImportRepositoryImpl(root))
    ..registerSingleton<AssetRepository>(AssetRepositoryImpl(server))
    ..registerSingleton<OpenPlayer>(openMediaPlayer)
    ..registerSingleton<CreateRecorder>(createAnswerRecorder)
    ..registerSingleton<ListMicrophones>(listMicrophones);
}

/// 화면이 함께 쓰는 동작. 테스트는 [now]로 통신 판정의 시각을 정한다.
void registerUseCases({DateTime Function() now = DateTime.now}) {
  locator
    ..registerSingleton(BrowseUseCases())
    ..registerSingleton(AuthUseCases(locator()))
    ..registerSingleton(InterviewUseCases(locator(), locator()))
    ..registerSingleton(FileImportUseCases(locator(), locator()))
    ..registerSingleton(
      TransferUseCases(locator(), locator(), locator(), locator<InterviewUseCases>()),
    )
    ..registerSingleton(NetworkUseCases(locator(), locator<TransferUseCases>(), now: now))
    ..registerSingleton(SessionUseCases(locator(), locator(), locator(), locator(), locator()))
    ..registerSingleton(AppCoordinator())
    ..registerSingleton(AppViewModel(
      locator(),
      locator(),
      locator(),
      locator(),
      locator(),
      locator(),
    ));
}
