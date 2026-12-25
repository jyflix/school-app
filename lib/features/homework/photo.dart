import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import 'paper_look.dart';

/// Photos are stored as text inside the homework. The last few are kept
/// decoded, so that every rebuild gets the same picture and nothing flickers.
Uint8List? photoBytes(String stored) {
  final known = _decoded.remove(stored);
  if (known != null) return _decoded[stored] = known;
  try {
    final bytes = base64Decode(stored);
    _decoded[stored] = bytes;
    if (_decoded.length > 6) _decoded.remove(_decoded.keys.first);
    return bytes;
  } on FormatException {
    return null;
  }
}

final _decoded = <String, Uint8List>{};

/// Asks for a photo of the work. Returns it ready to store, null when they
/// changed their mind, or a problem in words that say what to do.
Future<({String? photo, String? problem})> takePhoto(
  BuildContext context,
) async {
  final source = await pickOne(
    context,
    title: 'Add a photo of your work',
    options: ImageSource.values,
    label: (s) => switch (s) {
      ImageSource.camera => 'Take a photo',
      ImageSource.gallery => 'Choose from your photos',
    },
    leading: (s) => IconMark(
      s == ImageSource.camera
          ? Symbols.photo_camera_rounded
          : Symbols.photo_library_rounded,
      quiet: true,
    ),
  );
  if (source == null) return (photo: null, problem: null);
  final camera = source == ImageSource.camera;
  try {
    final picker = ImagePicker();
    if (!picker.supportsImageSource(source)) {
      return (photo: null, problem: _noCamera);
    }
    final file = await picker.pickImage(
      source: source,
      // Plenty to read handwriting by, and small enough to keep on a phone.
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 62,
      requestFullMetadata: false,
    );
    return file == null ? (photo: null, problem: null) : await _read(file);
  } on PlatformException catch (e) {
    return (
      photo: null,
      problem: switch (e.code) {
        'camera_access_denied' || 'camera_access_restricted' =>
          'The camera is switched off for Sundial. You can allow it in your '
              "phone's settings, or choose a photo you already have.",
        'photo_access_denied' || 'photo_access_restricted' =>
          'Sundial cannot see your photos. You can allow it in your '
              "phone's settings, or take a new photo.",
        'no_available_camera' => _noCamera,
        _ when camera =>
          'The camera did not open. Try again, or choose a photo you '
              'already have.',
        _ => _unreadable,
      },
    );
  } on Object {
    // No camera app, no plugin on this platform, or a file that went away.
    return (photo: null, problem: camera ? _noCamera : _unreadable);
  }
}

/// The photo that was being taken when Android closed the app to make room for
/// the camera, or null when there is none.
Future<String?> photoLeftBehind() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final file = (await ImagePicker().retrieveLostData()).file;
    return file == null ? null : (await _read(file)).photo;
  } on Object {
    // It is gone. They can take it again.
    return null;
  }
}

Future<({String? photo, String? problem})> _read(XFile file) async {
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) return (photo: null, problem: _unreadable);
  if (bytes.length > _most) {
    return (
      photo: null,
      problem: 'That photo is too big. Crop it or take a new one.',
    );
  }
  return (photo: base64Encode(bytes), problem: null);
}

const _most = 900 * 1024;
const _noCamera =
    'This device has no camera to use. Choose a photo you already have.';
const _unreadable = 'That photo could not be opened. Try another one.';

/// A photo stuck onto a page: as large as the space allows, with a white
/// border and a strip of tape.
class PhotoPrint extends StatefulWidget {
  const PhotoPrint(this.stored, {super.key, this.onRemove});

  final String stored;

  /// Shows a button on the photo that takes it off.
  final VoidCallback? onRemove;

  @override
  State<PhotoPrint> createState() => _PhotoPrintState();
}

class _PhotoPrintState extends State<PhotoPrint> {
  ImageStream? _stream;
  late final _listener = ImageStreamListener(
    (info, _) {
      final shape = info.image.width / info.image.height;
      info.dispose();
      if (mounted && shape != _shape) setState(() => _shape = shape);
    },
    onError: (_, _) {
      if (mounted) setState(() => _broken = true);
    },
  );

  /// Width over height, once the photo has been read.
  double? _shape;
  bool _broken = false;

  ImageProvider? get _image => switch (photoBytes(widget.stored)) {
    final bytes? => MemoryImage(bytes),
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _read();
  }

  @override
  void didUpdateWidget(PhotoPrint old) {
    super.didUpdateWidget(old);
    if (old.stored == widget.stored) return;
    _shape = null;
    _broken = false;
    _read();
  }

  void _read() {
    final image = _image;
    if (image == null) {
      _broken = true;
      return;
    }
    final next = image.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = next..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = PaperLook.of(context);
    final image = _image;
    if (_broken || image == null) {
      return Center(
        child: Text(
          'This photo cannot be shown.',
          style: context.type.small,
          textAlign: TextAlign.center,
        ),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _shape ?? 4 / 3,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: look.edge),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: _shape == null
                    ? null
                    : Image(
                        image: image,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        semanticLabel: 'Photo of the work',
                      ),
              ),
            ),
            Positioned(
              top: -9,
              left: 0,
              right: 0,
              child: Center(
                child: Transform.rotate(
                  angle: -.04,
                  child: Container(
                    width: 62,
                    height: 18,
                    color: look.deep.withValues(alpha: .78),
                  ),
                ),
              ),
            ),
            if (widget.onRemove case final remove?)
              PositionedDirectional(
                top: 9,
                end: 9,
                child: RoundButton(
                  icon: Symbols.close_rounded,
                  label: 'Remove the photo',
                  color: Colors.white,
                  background: const Color(0xFF14171F),
                  size: 44,
                  iconSize: 22,
                  onTap: remove,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens a photo on its own, to look at closely.
void viewPhoto(BuildContext context, String stored, {required String title}) =>
    context.push<void>(_PhotoPage(stored, title: title), name: 'photo');

class _PhotoPage extends StatelessWidget {
  const _PhotoPage(this.stored, {required this.title});

  final String stored;
  final String title;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: title,
    subtitle: 'Pinch to look closer.',
    children: [
      if (photoBytes(stored) case final bytes?)
        ClipRRect(
          borderRadius: BorderRadius.circular(Corners.control),
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.memory(bytes, semanticLabel: 'Photo of the work'),
          ),
        ),
    ],
  );
}
