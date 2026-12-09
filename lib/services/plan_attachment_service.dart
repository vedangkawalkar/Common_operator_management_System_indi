import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

enum PlanAttachmentType {
  pdf('pdf', 'PDF'),
  image('image', 'Image');

  const PlanAttachmentType(this.value, this.label);

  final String value;
  final String label;

  static PlanAttachmentType fromValue(String? raw) {
    return PlanAttachmentType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => PlanAttachmentType.pdf,
    );
  }

  static PlanAttachmentType fromFileName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return PlanAttachmentType.pdf;
    return PlanAttachmentType.image;
  }
}

/// Local-only brochure/plan attachment stored on device phone storage.
class PlanAttachment {
  const PlanAttachment({
    required this.planId,
    required this.filePath,
    required this.fileName,
    required this.type,
    required this.updatedAt,
  });

  final String planId;
  final String filePath;
  final String fileName;
  final PlanAttachmentType type;
  final DateTime updatedAt;

  bool get isPdf => type == PlanAttachmentType.pdf;
  bool get isImage => type == PlanAttachmentType.image;

  Map<String, dynamic> toMap() {
    return {
      'planId': planId,
      'filePath': filePath,
      'fileName': fileName,
      'type': type.value,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PlanAttachment.fromMap(Map<String, dynamic> map) {
    return PlanAttachment(
      planId: map['planId'] as String? ?? '',
      filePath: map['filePath'] as String? ?? '',
      fileName: map['fileName'] as String? ?? '',
      type: PlanAttachmentType.fromValue(map['type'] as String?),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updatedAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

/// Stores plan PDFs/images purely in the device's app documents directory
/// without uploading anything to Firebase Storage.
abstract class PlanAttachmentRepository {
  Future<Map<String, PlanAttachment>> loadAll();

  Future<PlanAttachment> saveAttachment({
    required String planId,
    required String sourcePath,
    required String fileName,
    required PlanAttachmentType type,
  });

  Future<void> removeAttachment(String planId);
}

class LocalPlanAttachmentRepository implements PlanAttachmentRepository {
  LocalPlanAttachmentRepository({Future<Directory> Function()? rootDirProvider})
      : _rootDirProvider = rootDirProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _rootDirProvider;

  Future<Directory> _attachmentsDir() async {
    final root = await _rootDirProvider();
    final dir = Directory('${root.path}${Platform.pathSeparator}plan_attachments');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _indexFile() async {
    final dir = await _attachmentsDir();
    return File('${dir.path}${Platform.pathSeparator}index.json');
  }

  @override
  Future<Map<String, PlanAttachment>> loadAll() async {
    try {
      final file = await _indexFile();
      if (!await file.exists()) return {};
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, PlanAttachment>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          final attachment = PlanAttachment.fromMap(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (attachment.filePath.isNotEmpty &&
              await File(attachment.filePath).exists()) {
            result[entry.key] = attachment;
          }
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeIndex(Map<String, PlanAttachment> map) async {
    final file = await _indexFile();
    final encoded = jsonEncode({
      for (final entry in map.entries) entry.key: entry.value.toMap(),
    });
    await file.writeAsString(encoded, flush: true);
  }

  @override
  Future<PlanAttachment> saveAttachment({
    required String planId,
    required String sourcePath,
    required String fileName,
    required PlanAttachmentType type,
  }) async {
    final dir = await _attachmentsDir();
    final current = await loadAll();

    // Remove previous local file if replacing.
    final previous = current[planId];
    if (previous != null && previous.filePath != sourcePath) {
      final oldFile = File(previous.filePath);
      if (await oldFile.exists()) {
        await oldFile.delete();
      }
    }

    final ext = _extractExtension(fileName, type);
    final sanitizedPlanId = planId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final destPath =
        '${dir.path}${Platform.pathSeparator}${sanitizedPlanId}_${DateTime.now().millisecondsSinceEpoch}$ext';

    await File(sourcePath).copy(destPath);

    final attachment = PlanAttachment(
      planId: planId,
      filePath: destPath,
      fileName: fileName,
      type: type,
      updatedAt: DateTime.now(),
    );

    current[planId] = attachment;
    await _writeIndex(current);
    return attachment;
  }

  @override
  Future<void> removeAttachment(String planId) async {
    final current = await loadAll();
    final removed = current.remove(planId);
    if (removed != null) {
      final file = File(removed.filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await _writeIndex(current);
  }

  String _extractExtension(String fileName, PlanAttachmentType type) {
    final dotIdx = fileName.lastIndexOf('.');
    if (dotIdx != -1 && dotIdx < fileName.length - 1) {
      return fileName.substring(dotIdx).toLowerCase();
    }
    return type == PlanAttachmentType.pdf ? '.pdf' : '.jpg';
  }
}

class InMemoryPlanAttachmentRepository implements PlanAttachmentRepository {
  InMemoryPlanAttachmentRepository({
    Map<String, PlanAttachment>? initialAttachments,
  }) {
    if (initialAttachments != null) {
      _store.addAll(initialAttachments);
    }
  }

  final Map<String, PlanAttachment> _store = {};

  @override
  Future<Map<String, PlanAttachment>> loadAll() async => Map.from(_store);

  @override
  Future<PlanAttachment> saveAttachment({
    required String planId,
    required String sourcePath,
    required String fileName,
    required PlanAttachmentType type,
  }) async {
    final item = PlanAttachment(
      planId: planId,
      filePath: sourcePath,
      fileName: fileName,
      type: type,
      updatedAt: DateTime.now(),
    );
    _store[planId] = item;
    return item;
  }

  @override
  Future<void> removeAttachment(String planId) async {
    _store.remove(planId);
  }
}
