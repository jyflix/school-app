import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Photos are stored as text inside the homework. The last few are kept
/// decoded, so that every rebuild gets the same picture and nothing flickers.
Uint8List? _bytes(String stored) {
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
Future<({WorkPhoto? photo, String? problem})> takePhoto(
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
Future<WorkPhoto?> photoLeftBehind() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final file = (await ImagePicker().retrieveLostData()).file;
    return file == null ? null : (await _read(file)).photo;
  } on Object {
    // It is gone. They can take it again.
    return null;
  }
}

Future<({WorkPhoto? photo, String? problem})> _read(XFile file) async {
  final bytes = await file.readAsBytes();
  if (bytes.length > _most) {
    return (
      photo: null,
      problem: 'That photo is too big. Crop it or take a new one.',
    );
  }
  try {
    final picture = await decodeImageFromList(bytes);
    final shape = picture.width / picture.height;
    picture.dispose();
    return (photo: WorkPhoto(base64Encode(bytes), shape: shape), problem: null);
  } on Object {
    return (photo: null, problem: _unreadable);
  }
}

const _most = 900 * 1024;
const _noCamera =
    'This device has no camera to use. Choose a photo you already have.';
const _unreadable = 'That photo could not be opened. Try another one.';

/// Reads a stored photo and builds with its shape, width over height. That is
/// null for as long as nobody knows it.
class PhotoReader extends StatefulWidget {
  const PhotoReader(this.photo, {super.key, required this.builder});

  final WorkPhoto photo;
  final Widget Function(
    BuildContext context,
    ImageProvider image,
    double? shape,
  )
  builder;

  @override
  State<PhotoReader> createState() => _PhotoReaderState();
}

class _PhotoReaderState extends State<PhotoReader> {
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

  late double? _shape = widget.photo.shape;
  bool _broken = false;

  ImageProvider? get _image => switch (_bytes(widget.photo.data)) {
    final bytes? => MemoryImage(bytes),
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _read();
  }

  @override
  void didUpdateWidget(PhotoReader old) {
    super.didUpdateWidget(old);
    if (old.photo.data == widget.photo.data) return;
    _shape = widget.photo.shape;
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
    return widget.builder(context, image, _shape);
  }
}
