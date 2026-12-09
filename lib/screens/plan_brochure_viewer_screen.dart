import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/plan_attachment_service.dart';

/// In-app viewer for a plan's locally stored PDF or Image brochure,
/// featuring a prominent top Back button to return to the Plans screen.
class PlanBrochureViewerScreen extends StatefulWidget {
  const PlanBrochureViewerScreen({
    super.key,
    required this.planName,
    required this.attachment,
  });

  final String planName;
  final PlanAttachment attachment;

  @override
  State<PlanBrochureViewerScreen> createState() =>
      _PlanBrochureViewerScreenState();
}

class _PlanBrochureViewerScreenState extends State<PlanBrochureViewerScreen> {
  List<Uint8List>? _pdfPageImages;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final file = File(widget.attachment.filePath);
    if (!file.existsSync()) {
      _loading = false;
      _error = 'File not found on device storage:\n${widget.attachment.fileName}';
    } else if (widget.attachment.isImage) {
      _loading = false;
    } else {
      _loadPdfContent(file);
    }
  }

  Future<void> _loadPdfContent(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final pages = <Uint8List>[];
      await for (final raster in Printing.raster(bytes, dpi: 150)) {
        pages.add(await raster.toPng());
      }
      if (mounted) {
        setState(() {
          _pdfPageImages = pages;
          _loading = false;
          if (pages.isEmpty) {
            _error = 'PDF contains no renderable pages.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to open PDF: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final att = widget.attachment;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Plans',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.planName,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${att.type.label} • ${att.fileName}',
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Back'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(context, att),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PlanAttachment att) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Loading plan brochure...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Plans'),
              ),
            ],
          ),
        ),
      );
    }

    if (att.isImage) {
      return InteractiveViewer(
        minScale: 0.5,
        maxScale: 5.0,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Image.file(
              File(att.filePath),
              fit: BoxFit.contain,
              errorBuilder: (_, error, _) => Text('Failed to load image: $error'),
            ),
          ),
        ),
      );
    }

    final pages = _pdfPageImages ?? const <Uint8List>[];
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: pages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Page ${index + 1} of ${pages.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: Image.memory(
                  pages[index],
                  fit: BoxFit.fitWidth,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
