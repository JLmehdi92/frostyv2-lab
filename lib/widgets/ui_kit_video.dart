import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class UiKitVideo extends StatelessWidget {
  const UiKitVideo({super.key, required this.viewType, required this.id});

  final String viewType;
  final int id;

  @override
  Widget build(BuildContext context) => MetaData(
    behavior: HitTestBehavior.opaque,
    child: IgnorePointer(
      child: UiKitView(
        key: ValueKey(id),
        viewType: viewType,
        creationParams: {'id': id},
        creationParamsCodec: const StandardMessageCodec(),
      ),
    ),
  );
}
