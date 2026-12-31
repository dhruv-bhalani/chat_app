import 'dart:convert';
import 'dart:io';

import 'package:chat_app/helper/context_extensions.dart';
import 'package:chat_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const MethodChannel _mediaChannel = MethodChannel('com.example.chat_app/media');

/// Resolves raw image bytes from memory, a `data:` URI, a local file path, or an HTTP URL.
Future<Uint8List?> resolveImageBytes({
  Uint8List? bytes,
  String? imageSource,
}) async {
  if (bytes != null && bytes.isNotEmpty) return bytes;
  final src = imageSource?.trim() ?? '';
  if (src.isEmpty) return null;

  try {
    if (src.startsWith('http://') || src.startsWith('https://')) {
      final res =
          await http.get(Uri.parse(src)).timeout(const Duration(seconds: 15));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return res.bodyBytes;
      }
      return null;
    }
    if (src.startsWith('data:image')) {
      final comma = src.indexOf(',');
      if (comma != -1) {
        return base64Decode(src.substring(comma + 1));
      }
    }
    final file = File(src);
    if (await file.exists()) {
      return await file.readAsBytes();
    }
  } catch (_) {}
  return null;
}

/// Saves an image straight to the device Gallery (`Pictures/Chat App` on Android)
/// and returns `(ok, message)` so dialogs & snackbars can show exact feedback.
Future<({bool ok, String message})> saveChatImageToGallery({
  Uint8List? bytes,
  String? imageSource,
  String? fileName,
}) async {
  final data = await resolveImageBytes(bytes: bytes, imageSource: imageSource);
  if (data == null || data.isEmpty) {
    return (ok: false, message: 'Could not read image data');
  }

  final isPng = data.length > 3 &&
      data[0] == 0x89 &&
      data[1] == 0x50 &&
      data[2] == 0x4E &&
      data[3] == 0x47;
  final ext = isPng ? 'png' : 'jpg';
  final mime = isPng ? 'image/png' : 'image/jpeg';
  final safeName =
      fileName ?? 'chat_app_${DateTime.now().millisecondsSinceEpoch}.$ext';

  try {
    final ok = await _mediaChannel.invokeMethod<bool>(
      'saveImage',
      <String, dynamic>{
        'bytes': data,
        'fileName': safeName,
        'mimeType': mime,
      },
    );
    if (ok == true) {
      return (ok: true, message: 'Saved to Gallery (Pictures/Chat App)');
    }
    return (ok: false, message: 'Gallery save returned false');
  } on MissingPluginException {
    return (
      ok: false,
      message: 'Please Stop & Run (full rebuild) the app once',
    );
  } on PlatformException catch (e) {
    return (ok: false, message: e.message ?? 'Save failed (${e.code})');
  } catch (e) {
    return (ok: false, message: 'Download failed: $e');
  }
}

/// Full-screen zoomable photo viewer with visible in-overlay Download feedback.
Future<void> openChatImageViewer({
  required BuildContext context,
  Uint8List? bytes,
  String? imageSource,
  String title = 'Photo',
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FullImageViewerDialog(
      bytes: bytes,
      imageSource: imageSource,
      title: title,
    ),
  );
}

class _FullImageViewerDialog extends StatefulWidget {
  final Uint8List? bytes;
  final String? imageSource;
  final String title;

  const _FullImageViewerDialog({
    this.bytes,
    this.imageSource,
    required this.title,
  });

  @override
  State<_FullImageViewerDialog> createState() => _FullImageViewerDialogState();
}

class _FullImageViewerDialogState extends State<_FullImageViewerDialog> {
  bool _downloading = false;
  bool? _lastOk;
  String? _statusMessage;

  Future<void> _download() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _statusMessage = null;
    });
    final res = await saveChatImageToGallery(
      bytes: widget.bytes,
      imageSource: widget.imageSource,
    );
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _lastOk = res.ok;
      _statusMessage = res.message;
    });
  }

  Widget _buildImage() {
    if (widget.bytes != null) {
      return Image.memory(widget.bytes!, fit: BoxFit.contain);
    }
    final src = widget.imageSource?.trim() ?? '';
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return Image.network(src, fit: BoxFit.contain);
    }
    if (src.startsWith('data:image')) {
      final comma = src.indexOf(',');
      if (comma != -1) {
        return Image.memory(
          base64Decode(src.substring(comma + 1)),
          fit: BoxFit.contain,
        );
      }
    }
    final file = File(src);
    if (file.existsSync()) {
      return Image.file(file, fit: BoxFit.contain);
    }
    return const Icon(
      Icons.broken_image_outlined,
      color: Color(0xFFFFFFFF),
      size: 48,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSaved = _lastOk == true;
    return Dialog.fullscreen(
      backgroundColor: const Color(0xFF000000),
      child: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              maxScale: 4,
              child: _buildImage(),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(context.responsiveSize(14)),
              child: Row(
                children: [
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x99000000),
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(12)),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFFFFFFFF),
                        fontSize: context.responsiveFontSize(16),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(width: context.responsiveSize(8)),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isSaved ? AppColors.gold : AppColors.emerald,
                      foregroundColor: isSaved
                          ? const Color(0xFF1A1205)
                          : const Color(0xFFFFFFFF),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          context.responsiveSize(18),
                        ),
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: context.responsiveSize(14),
                        vertical: context.responsiveSize(9),
                      ),
                    ),
                    onPressed: _downloading ? null : _download,
                    icon: _downloading
                        ? SizedBox(
                            width: context.responsiveSize(16),
                            height: context.responsiveSize(16),
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFFFFFFFF),
                            ),
                          )
                        : Icon(
                            isSaved
                                ? Icons.check_circle_rounded
                                : Icons.download_rounded,
                            size: context.responsiveSize(19),
                          ),
                    label: Text(
                      _downloading ? 'Saving...' : (isSaved ? 'Saved' : 'Save'),
                      style: TextStyle(
                        fontSize: context.responsiveFontSize(13),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Visible status pill inside the fullscreen dialog (never hidden underneath!)
          if (_statusMessage != null)
            Positioned(
              left: context.responsiveSize(20),
              right: context.responsiveSize(20),
              bottom: context.responsiveSize(28),
              child: SafeArea(
                top: false,
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.responsiveSize(16),
                      vertical: context.responsiveSize(10),
                    ),
                    decoration: BoxDecoration(
                      color: isSaved
                          ? const Color(0xEE063323)
                          : const Color(0xEE3B1018),
                      borderRadius: BorderRadius.circular(
                        context.responsiveSize(22),
                      ),
                      border: Border.all(
                        color: isSaved ? AppColors.emerald : AppColors.coral,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSaved
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          color: isSaved ? AppColors.emerald : AppColors.coral,
                          size: context.responsiveSize(18),
                        ),
                        SizedBox(width: context.responsiveSize(8)),
                        Flexible(
                          child: Text(
                            _statusMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color(0xFFFFFFFF),
                              fontSize: context.responsiveFontSize(12.5),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
