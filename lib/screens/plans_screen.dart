import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/plan.dart';
import '../services/plan_attachment_service.dart';
import '../state/cable_store.dart';
import '../state/plan_attachments_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badges.dart';
import 'plan_brochure_viewer_screen.dart';

class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  Future<void> _showPlanSheet(
    BuildContext context, {
    Plan? existingPlan,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PlanFormSheet(existingPlan: existingPlan),
    );
  }

  void _openViewer(
    BuildContext context,
    Plan plan,
    PlanAttachment attachment,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlanBrochureViewerScreen(
          planName: plan.name,
          attachment: attachment,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(cableStoreProvider);
    final plans = ref.watch(plansListProvider);
    final bestSellers = ref.watch(bestSellerPlansProvider);
    final attachments = ref.watch(planAttachmentsProvider);
    final perfByPlanId = {
      for (final perf in bestSellers) perf.plan.id: perf,
    };
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Plans (${plans.length})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showPlanSheet(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Plan'),
            ),
          ),
        ],
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : plans.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tv_off_outlined,
                          size: 48, color: scheme.outline),
                      const SizedBox(height: 12),
                      const Text('No plans configured yet.'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => _showPlanSheet(context),
                        child: const Text('Create First Plan'),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  itemCount: plans.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) {
                    final plan = plans[idx];
                    final perf = perfByPlanId[plan.id];
                    final activeSubs = perf?.activeSubscribers ?? 0;
                    final attachment = attachments[plan.id];

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        plan.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${formatCurrency(plan.price)} / ${plan.billingCycleDays} days',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: scheme.primary,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton.filledTonal(
                                  tooltip: 'Edit Plan',
                                  onPressed: () => _showPlanSheet(
                                    context,
                                    existingPlan: plan,
                                  ),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                StatusPill(
                                  label: '${plan.hdChannelsCount} HD',
                                  backgroundColor: scheme.primaryContainer,
                                  foregroundColor: scheme.onPrimaryContainer,
                                  icon: Icons.hd_outlined,
                                ),
                                StatusPill(
                                  label: '${plan.nonHdChannelsCount} Non-HD',
                                  backgroundColor:
                                      scheme.surfaceContainerHighest,
                                  foregroundColor: scheme.onSurfaceVariant,
                                  icon: Icons.tv_outlined,
                                ),
                                StatusPill(
                                  label: '${plan.totalChannels} Total Channels',
                                  backgroundColor: scheme.secondaryContainer,
                                  foregroundColor: scheme.onSecondaryContainer,
                                ),
                                StatusPill(
                                  label: '$activeSubs Active Subs',
                                  backgroundColor: const Color(0xFFDCFCE7),
                                  foregroundColor: const Color(0xFF15803D),
                                  icon: Icons.people_outline,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(height: 1),
                            const SizedBox(height: 10),
                            if (attachment != null)
                              Row(
                                children: [
                                  Icon(
                                    attachment.isPdf
                                        ? Icons.picture_as_pdf_outlined
                                        : Icons.image_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      attachment.fileName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonalIcon(
                                    onPressed: () => _openViewer(
                                      context,
                                      plan,
                                      attachment,
                                    ),
                                    icon: Icon(
                                      attachment.isPdf
                                          ? Icons.picture_as_pdf_rounded
                                          : Icons.photo_library_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      attachment.isPdf
                                          ? 'View PDF'
                                          : 'View Image',
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Icon(
                                    Icons.attach_file_outlined,
                                    size: 17,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'No PDF or image attached on this phone',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _showPlanSheet(
                                      context,
                                      existingPlan: plan,
                                    ),
                                    icon: const Icon(
                                      Icons.upload_file_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Add PDF/Image'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _PlanFormSheet extends ConsumerStatefulWidget {
  const _PlanFormSheet({this.existingPlan});

  final Plan? existingPlan;

  @override
  ConsumerState<_PlanFormSheet> createState() => _PlanFormSheetState();
}

class _PlanFormSheetState extends ConsumerState<_PlanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _hdCtrl;
  late final TextEditingController _nonHdCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _daysCtrl;
  bool _saving = false;

  // Staged local attachment changes applied on Save.
  String? _pendingFilePath;
  String? _pendingFileName;
  PlanAttachmentType? _pendingType;
  bool _removeExistingAttachment = false;

  bool get _isEditing => widget.existingPlan != null;

  @override
  void initState() {
    super.initState();
    final plan = widget.existingPlan;
    _nameCtrl = TextEditingController(text: plan?.name ?? '');
    _hdCtrl = TextEditingController(
      text: plan != null ? '${plan.hdChannelsCount}' : '',
    );
    _nonHdCtrl = TextEditingController(
      text: plan != null ? '${plan.nonHdChannelsCount}' : '',
    );
    _priceCtrl = TextEditingController(
      text: plan != null
          ? plan.price.toStringAsFixed(
              plan.price == plan.price.roundToDouble() ? 0 : 2,
            )
          : '',
    );
    _daysCtrl = TextEditingController(
      text: plan != null ? '${plan.billingCycleDays}' : '30',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hdCtrl.dispose();
    _nonHdCtrl.dispose();
    _priceCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBrochure() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
      );
      if (picked == null) return;

      final path = picked.path;
      if (path == null || path.isEmpty) return;

      setState(() {
        _pendingFilePath = path;
        _pendingFileName = picked.name;
        _pendingType = PlanAttachmentType.fromFileName(picked.name);
        _removeExistingAttachment = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick file: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    try {
      final notifier = ref.read(cableStoreProvider.notifier);
      final attachmentsNotifier = ref.read(planAttachmentsProvider.notifier);
      final name = _nameCtrl.text.trim();
      final hd = int.parse(_hdCtrl.text.trim());
      final nonHd = int.parse(_nonHdCtrl.text.trim());
      final price = double.parse(_priceCtrl.text.trim());
      final days = int.parse(_daysCtrl.text.trim());

      final String savedPlanId;
      if (_isEditing) {
        savedPlanId = widget.existingPlan!.id;
        await notifier.updatePlan(
          widget.existingPlan!.copyWith(
            name: name,
            hdChannelsCount: hd,
            nonHdChannelsCount: nonHd,
            price: price,
            billingCycleDays: days,
          ),
        );
      } else {
        final created = await notifier.addPlan(
          name: name,
          hdChannelsCount: hd,
          nonHdChannelsCount: nonHd,
          price: price,
          billingCycleDays: days,
        );
        savedPlanId = created.id;
      }

      if (_pendingFilePath != null &&
          _pendingFileName != null &&
          _pendingType != null) {
        await attachmentsNotifier.saveAttachment(
          planId: savedPlanId,
          sourcePath: _pendingFilePath!,
          fileName: _pendingFileName!,
          type: _pendingType!,
        );
      } else if (_removeExistingAttachment && _isEditing) {
        await attachmentsNotifier.removeAttachment(savedPlanId);
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Updated "$name" for future renewals'
                  : 'Added plan "$name"',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving plan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final existingAttachment = _isEditing
        ? ref.watch(planAttachmentsProvider)[widget.existingPlan!.id]
        : null;

    final String? displayFileName = _pendingFileName ??
        (_removeExistingAttachment ? null : existingAttachment?.fileName);
    final PlanAttachmentType? displayType = _pendingType ??
        (_removeExistingAttachment ? null : existingAttachment?.type);

    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: bottomInset + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isEditing ? 'Edit Plan' : 'Add Plan',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (_isEditing) ...[
                const SizedBox(height: 6),
                Text(
                  'Price & channel updates apply to future renewals and new '
                  'subscribers. Past payment records remain unchanged.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Plan Name',
                  hintText: 'e.g. Family Value HD',
                  prefixIcon: Icon(Icons.live_tv_outlined),
                ),
                validator: (val) => (val == null || val.trim().isEmpty)
                    ? 'Enter a plan name'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _hdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'HD Channels',
                        prefixIcon: Icon(Icons.hd_outlined),
                      ),
                      validator: (val) {
                        final n = int.tryParse((val ?? '').trim());
                        if (n == null || n < 0) return 'Invalid count';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _nonHdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Non-HD Channels',
                        prefixIcon: Icon(Icons.tv_outlined),
                      ),
                      validator: (val) {
                        final n = int.tryParse((val ?? '').trim());
                        if (n == null || n < 0) return 'Invalid count';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Total Price',
                        prefixText: '₹ ',
                      ),
                      validator: (val) {
                        final p = double.tryParse((val ?? '').trim());
                        if (p == null || p <= 0) return 'Enter price > 0';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _daysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Cycle (Days)',
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                      validator: (val) {
                        final d = int.tryParse((val ?? '').trim());
                        if (d == null || d <= 0) return 'Days > 0';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.folder_copy_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Plan Brochure (PDF / Image • Saved on Phone)',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (displayFileName != null && displayType != null)
                      Row(
                        children: [
                          StatusPill(
                            label: displayType.label,
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                            icon: displayType == PlanAttachmentType.pdf
                                ? Icons.picture_as_pdf_outlined
                                : Icons.image_outlined,
                            compact: true,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              displayFileName,
                              style: Theme.of(context).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove attachment',
                            onPressed: () {
                              setState(() {
                                _pendingFilePath = null;
                                _pendingFileName = null;
                                _pendingType = null;
                                _removeExistingAttachment = true;
                              });
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: scheme.error,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'Attach a channel list PDF or image to show customers.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _pickBrochure,
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: Text(
                        displayFileName != null
                            ? 'Replace PDF / Image'
                            : 'Upload PDF / Image',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isEditing ? 'Save Changes' : 'Create Plan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
