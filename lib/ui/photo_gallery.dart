import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/controller.dart';
import 'screens.dart';

class PhotoGalleryScreen extends StatefulWidget {
  const PhotoGalleryScreen({
    super.key,
    required this.controller,
    required this.id,
  });
  final LivingController controller;
  final String id;
  @override
  State<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends State<PhotoGalleryScreen> {
  final pager = PageController();
  int index = 0;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    resolve();
  }

  Future<void> resolve() async {
    try {
      await widget.controller.ensureHome(widget.id);
    } catch (_) {
      /* Property fallback is shown below. */
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = findHome(widget.controller, widget.id);
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (home == null) {
      return missingHome(context);
    }
    final photos = home.gallery;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back to property',
          onPressed: () => context.go('/homes/${home.id}'),
          icon: const Icon(Icons.close),
        ),
        title: Text('${home.name} · ${index + 1} / ${photos.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: pager,
              itemCount: photos.length,
              onPageChanged: (v) => setState(() => index = v),
              itemBuilder: (context, i) => InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: photos[i].startsWith('assets/')
                      ? Image.asset(
                          photos[i],
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white,
                            size: 50,
                          ),
                        )
                      : Image.network(
                          photos[i],
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white,
                            size: 50,
                          ),
                        ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Previous photo',
                  onPressed: index == 0
                      ? null
                      : () => pager.previousPage(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        ),
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                ),
                const Flexible(
                  child: Text(
                    'Swipe to browse · pinch/scroll to zoom',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: 'Next photo',
                  onPressed: index >= photos.length - 1
                      ? null
                      : () => pager.nextPage(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        ),
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Text(
              'Alta property photography. No competitor listing images.',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
