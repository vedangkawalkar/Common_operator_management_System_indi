import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/plan_attachment_service.dart';

final planAttachmentRepositoryProvider =
    Provider<PlanAttachmentRepository>((ref) {
  return LocalPlanAttachmentRepository();
});

final planAttachmentsProvider =
    NotifierProvider<PlanAttachmentsNotifier, Map<String, PlanAttachment>>(
  PlanAttachmentsNotifier.new,
);

class PlanAttachmentsNotifier extends Notifier<Map<String, PlanAttachment>> {
  @override
  Map<String, PlanAttachment> build() {
    final repo = ref.watch(planAttachmentRepositoryProvider);
    Future.microtask(() async {
      final loaded = await repo.loadAll();
      state = loaded;
    });
    return const {};
  }

  Future<PlanAttachment> saveAttachment({
    required String planId,
    required String sourcePath,
    required String fileName,
    required PlanAttachmentType type,
  }) async {
    final repo = ref.read(planAttachmentRepositoryProvider);
    final saved = await repo.saveAttachment(
      planId: planId,
      sourcePath: sourcePath,
      fileName: fileName,
      type: type,
    );
    state = {...state, planId: saved};
    return saved;
  }

  Future<void> removeAttachment(String planId) async {
    final repo = ref.read(planAttachmentRepositoryProvider);
    await repo.removeAttachment(planId);
    final next = Map<String, PlanAttachment>.from(state);
    next.remove(planId);
    state = next;
  }
}
