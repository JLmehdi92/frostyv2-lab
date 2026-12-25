import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:onset/widgets/ui_kit_video.dart';

class IvsSurface extends StatelessWidget {
  const IvsSurface({super.key, required this.id});

  static const viewType = 'onset/ivs-view';

  final int id;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return Texture(textureId: id);
    }
    return UiKitVideo(viewType: viewType, id: id);
  }
}
