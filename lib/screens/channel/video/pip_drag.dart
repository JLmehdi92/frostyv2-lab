import 'dart:math' as math;

import 'package:flutter/widgets.dart';

const kPipTriggerDistance = 80.0;
const kPipFlickDistance = 48.0;
const kPipFlickVelocity = 600.0;
const kSystemEdge = 32.0;

bool startsInSystemEdge(double y, MediaQueryData media) =>
    y <
    math.max(media.viewPadding.top, media.systemGestureInsets.top) +
        kSystemEdge;

bool pipDragCommits({required double distance, required double velocity}) =>
    distance >= kPipTriggerDistance ||
    (distance >= kPipFlickDistance && velocity > kPipFlickVelocity);
