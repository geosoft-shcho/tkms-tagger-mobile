import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/source_file.dart';
import '../../domain/repositories/file_import_repository.dart';
import '../../domain/repositories/interview_repository.dart';

class FileImportRepositoryImpl implements FileImportRepository {
  static const String _CAMERA_DENIED_CODE = 'camera_access_denied';

  final Directory _root;
  final ImagePicker _imagePicker = ImagePicker();
  String _userId = '';

  FileImportRepositoryImpl(this._root);

  Directory get _captureDirectory => Directory('${_root.path}/users/$_userId/captures');

  @override
  Future<List<NewFile>> pickFiles({required bool onlyGallery}) async {
    // iPhone의 HEIC와 HEVC를 피한다.
    const darwinOptions = DarwinOptions(assetRepresentationMode: DarwinAssetRepresentationMode.compatible);
    final files = onlyGallery
        ? await FilePicker.pickFiles(type: FileType.media, darwinOptions: darwinOptions)
        : await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: MediaType.TYPES_BY_EXTENSION.keys.toList(),
            darwinOptions: darwinOptions,
          );
    return [for (final file in files) NewFile(name: file.name, read: () => file.xFile.openRead())];
  }

  @override
  Future<NewFile?> capture(CaptureKind kind, {required String baseName}) async {
    try {
      final shot = kind == CaptureKind.photo
          ? await _imagePicker.pickImage(source: ImageSource.camera)
          : await _imagePicker.pickVideo(source: ImageSource.camera);
      return shot == null ? null : await _keep(shot, baseName);
    } on PlatformException catch (error) {
      if (error.code == _CAMERA_DENIED_CODE) throw const CaptureDeniedException();
      rethrow;
    }
  }

  @override
  Future<List<NewFile>> open({required String userId, required String baseName}) async {
    _userId = userId;
    if (!kIsWeb && Platform.isAndroid) {
      final lost = await _imagePicker.retrieveLostData();
      for (final (index, shot) in (lost.files ?? const <XFile>[]).indexed) {
        await _keep(shot, '${baseName}_${index + 1}');
      }
    }
    if (!_captureDirectory.existsSync()) return const [];
    final files = _captureDirectory.listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
    return [for (final file in files) _toNewFile(file)];
  }

  @override
  Future<void> deleteCapture(String name) async {
    final file = File('${_captureDirectory.path}/$name');
    if (file.existsSync()) await file.delete();
  }

  @override
  Future<bool> saveToGallery(String name, CaptureKind kind) async {
    if (kIsWeb) return true;
    final path = '${_captureDirectory.path}/$name';
    try {
      kind == CaptureKind.photo ? await Gal.putImage(path) : await Gal.putVideo(path);
      return true;
    } on GalException {
      return false;
    }
  }

  /// 시스템이 지울 수 있는 임시 폴더에서 바로 꺼낸다.
  Future<NewFile> _keep(XFile shot, String baseName) async {
    await _captureDirectory.create(recursive: true);
    final extension = shot.name.split('.').last.toLowerCase();
    final kept = File('${_captureDirectory.path}/$baseName.$extension');
    if (kIsWeb) {
      await kept.writeAsBytes(await shot.readAsBytes());
    } else {
      await File(shot.path).copy(kept.path);
      await File(shot.path).delete();
    }
    return _toNewFile(kept);
  }

  NewFile _toNewFile(File file) =>
      NewFile(name: file.path.split('/').last, read: file.openRead, isCapturedInApp: true);
}
