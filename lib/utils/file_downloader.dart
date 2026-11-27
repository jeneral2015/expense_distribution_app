import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io' as io;

/// حفظ قاعدة البيانات مباشرة على الجهاز (أندرويد / ويندوز / سطح المكتب)
Future<bool> saveDatabaseToDevice(String fileName, Uint8List bytes) async {
  if (kIsWeb) {
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: fileName, mimeType: 'application/x-sqlite3')],
      text: 'Backup',
    );
    return true;
  }

  String normalizedFileName = fileName;
  if (!normalizedFileName.toLowerCase().endsWith('.db')) {
    normalizedFileName += '.db';
  }

  final String? outputPath = await FilePicker.platform.saveFile(
    dialogTitle: 'حفظ قاعدة البيانات',
    fileName: normalizedFileName,
    allowedExtensions: ['db'],
    type: FileType.custom,
    bytes: bytes,
  );

  if (outputPath == null) {
    return false; // ألغى المستخدم العملية
  }

  // على أنظمة سطح المكتب (مثل ويندوز)، نتحقق من كتابة الملف والامتداد
  if (io.Platform.isWindows || io.Platform.isLinux || io.Platform.isMacOS) {
    String finalPath = outputPath;
    if (!finalPath.toLowerCase().endsWith('.db')) {
      finalPath += '.db';
    }
    final file = io.File(finalPath);
    if (!await file.exists() || (await file.length()) != bytes.length) {
      await file.writeAsBytes(bytes, flush: true);
    }
  }

  return true;
}

/// مشاركة قاعدة البيانات عبر نافذة المشاركة (Share Sheet) مع كتابة الملف أولاً
/// في مسار مؤقت وتحديد نوع الوسائط application/x-sqlite3 لمنع تحويله إلى bin على أندرويد
Future<void> shareDatabaseFile(String fileName, Uint8List bytes) async {
  String normalizedFileName = fileName;
  if (!normalizedFileName.toLowerCase().endsWith('.db')) {
    normalizedFileName += '.db';
  }

  if (kIsWeb) {
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: normalizedFileName, mimeType: 'application/x-sqlite3')],
      text: 'Backup',
    );
  } else {
    final tempDir = await io.Directory.systemTemp.createTemp('db_backup_');
    final filePath = '${tempDir.path}/$normalizedFileName';
    final file = io.File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, name: normalizedFileName, mimeType: 'application/x-sqlite3')],
      text: 'Backup',
    );
  }
}

/// دالة عامة للتنزيل أو الحفظ للتوافق مع الاستدعاءات الحالية
Future<void> downloadOrSaveFile(String fileName, Uint8List bytes) async {
  if (kIsWeb) {
    await shareDatabaseFile(fileName, bytes);
  } else if (io.Platform.isWindows) {
    await saveDatabaseToDevice(fileName, bytes);
  } else {
    // Android/iOS
    await shareDatabaseFile(fileName, bytes);
  }
}
