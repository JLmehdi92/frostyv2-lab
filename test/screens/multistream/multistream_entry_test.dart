import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a live stream on the low-latency player opens multistream', () {
    final source = File(
      'lib/screens/channel/video/video_overlay.dart',
    ).readAsStringSync().replaceAll(RegExp(r'\s'), '');

    expect(
      source,
      contains(
        'if(videoStorecasefinalIvsVideoStoreivs'
        "whenivs.streamInfo!=null)SheetRow(key:constValueKey('multistream'),",
      ),
    );
    expect(
      source,
      contains('unawaited(openMultistream(screenContext,ivs.streamInfo!));'),
    );
  });
}
