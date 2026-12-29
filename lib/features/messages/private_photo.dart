import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Keep image bytes local to the mounted message. Never construct a public URL.
class PrivatePhoto extends StatefulWidget {
  const PrivatePhoto({super.key, required this.load});
  final Future<Uint8List> Function() load;

  @override
  State<PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<PrivatePhoto> {
  late Future<Uint8List> _request = widget.load();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 198,
    height: 148,
    child: FutureBuilder<Uint8List>(
      future: _request,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (snapshot.hasError) {
          return TextButton(
            onPressed: () => setState(() => _request = widget.load()),
            child: Text(
              '重新加载图片',
              style: TextStyle(color: DefaultTextStyle.of(context).style.color),
            ),
          );
        }
        if (bytes == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              child: SafeArea(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: InteractiveViewer(
                        maxScale: 5,
                        child: Image.memory(bytes, fit: BoxFit.contain),
                      ),
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        tooltip: '关闭预览',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              cacheWidth: 480,
              semanticLabel: '查看图片',
            ),
          ),
        );
      },
    ),
  );
}
