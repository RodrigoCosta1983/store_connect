import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

Future<XFile?> pickProductImage() => ImagePicker().pickImage(
  source: ImageSource.gallery, imageQuality: 50, maxWidth: 600,
);

typedef ProductPhotoUpload = Future<String> Function(LocalProductPhoto photo, String objectId);

class LocalProductPhoto {
  final Uint8List bytes;
  final _upload = WebProductPhoto();

  LocalProductPhoto(this.bytes) { ProductPhotoFormat.detect(bytes); }

  Future<String> resolve({
    required String Function(String extension) newPath,
    required Future<void> Function(String path, Uint8List bytes, String type) upload,
    required Future<String> Function(String path) downloadUrl,
    String Function(Object error)? errorCode,
  }) => _upload.resolve(bytes, newPath: newPath, upload: upload, downloadUrl: downloadUrl, errorCode: errorCode);
}

Future<String> uploadStoreProductPhoto(String storeId, LocalProductPhoto photo, String objectId) => photo.resolve(
  newPath: (extension) => 'product_images/$storeId/$objectId.$extension',
  upload: (path, bytes, type) => FirebaseStorage.instance.ref(path).putData(bytes, SettableMetadata(contentType: type)),
  downloadUrl: (path) => FirebaseStorage.instance.ref(path).getDownloadURL(),
  errorCode: (error) => error is FirebaseException ? error.code : 'unknown',
);

class ProductPhotoFormat {
  final String extension, contentType;
  const ProductPhotoFormat(this.extension, this.contentType);
  static ProductPhotoFormat detect(Uint8List bytes) {
    bool starts(List<int> signature) => bytes.length >= signature.length &&
        List.generate(signature.length, (i) => bytes[i] == signature[i]).every((v) => v);
    if (starts([0xff, 0xd8, 0xff])) return const ProductPhotoFormat('jpg', 'image/jpeg');
    if (starts([137, 80, 78, 71, 13, 10, 26, 10])) return const ProductPhotoFormat('png', 'image/png');
    if (starts([71, 73, 70, 56, 55, 97]) || starts([71, 73, 70, 56, 57, 97])) {
      return const ProductPhotoFormat('gif', 'image/gif');
    }
    if (bytes.length >= 12 && starts([82, 73, 70, 70]) &&
        bytes[8] == 87 && bytes[9] == 69 && bytes[10] == 66 && bytes[11] == 80) {
      return const ProductPhotoFormat('webp', 'image/webp');
    }
    throw const ProductPhotoFailure('formato', 'unsupported-image');
  }
}

class ProductPhotoFailure implements Exception {
  final String stage, code;
  const ProductPhotoFailure(this.stage, this.code);
}

/// Session-only image reuse. No product command, ID, stock or payment is changed.
/// A lost upload response retries the same object/bytes, never a new path.
class WebProductPhoto {
  Uint8List? _source;
  String? _path, _url;
  ProductPhotoFormat? _format;
  bool _uploaded = false;

  Future<String> resolve(Uint8List bytes, {
    required String Function(String extension) newPath,
    required Future<void> Function(String path, Uint8List bytes, String contentType) upload,
    required Future<String> Function(String path) downloadUrl,
    String Function(Object error)? errorCode,
  }) async {
    if (!identical(bytes, _source)) {
      final format = ProductPhotoFormat.detect(bytes);
      final path = newPath(format.extension);
      _source = bytes; _format = format; _path = path; _url = null; _uploaded = false;
    }
    String code(Object e) {
      final value = errorCode?.call(e) ?? 'unknown';
      return RegExp(r'^[a-z0-9-]{1,60}$').hasMatch(value) ? value : 'unknown';
    }
    if (_url != null) return _url!;
    if (!_uploaded) {
      try { await upload(_path!, bytes, _format!.contentType); _uploaded = true; }
      catch (e) { throw ProductPhotoFailure('envio', code(e)); }
    }
    try {
      final url = await downloadUrl(_path!);
      if (url.trim().isEmpty) throw const ProductPhotoFailure('referência', 'empty-download-url');
      _url = url; return url;
    } on ProductPhotoFailure { rethrow; }
    catch (e) { throw ProductPhotoFailure('referência', code(e)); }
  }
}
