import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('every pod is built for iOS 15, the oldest Xcode 27 accepts', () {
    final podfile = read('ios/Podfile');

    expect(
      podfile,
      matches(RegExp(r"^platform :ios, '15\.0'", multiLine: true)),
    );
    expect(
      podfile.substring(podfile.indexOf('post_install')),
      contains("build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'"),
    );
    expect(
      RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+);')
          .allMatches(read('ios/Runner.xcodeproj/project.pbxproj'))
          .map((match) => match[1])
          .toSet(),
      {'15.0'},
    );
  });

  test('the app starts with a scene, which the iOS 27 SDK requires', () {
    final plist = read('ios/Runner/Info.plist');
    expect(plist, contains('<key>UIApplicationSceneManifest</key>'));
    expect(
      plist,
      contains('<string>\$(PRODUCT_MODULE_NAME).SceneDelegate</string>'),
    );
    expect(
      plist,
      matches(
        RegExp(r'<key>UISceneStoryboardFile</key>\s*<string>Main</string>'),
      ),
    );

    final delegate = read('ios/Runner/AppDelegate.swift');
    expect(
      delegate,
      contains(
        'class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate',
      ),
    );
    final engineReady = delegate.indexOf('didInitializeImplicitFlutterEngine');
    expect(engineReady, isNonNegative);
    for (final registration in [
      'GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)',
      'IvsPlayerManager(messenger:',
      'withId: "onset/ivs-view"',
      'withId: "onset/clip-view"',
    ]) {
      expect(delegate.indexOf(registration), greaterThan(engineReady));
    }
  });

  test('every native file is part of the Xcode project', () {
    final project = read('ios/Runner.xcodeproj/project.pbxproj');
    final files = Directory('ios/Runner')
        .listSync()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => name.endsWith('.swift') || name.endsWith('.m'));

    expect(files, containsAll(['AppDelegate.swift', 'IvsPlayer.swift']));
    for (final name in files) {
      expect(project, contains('/* $name in Sources */,'), reason: name);
    }
  });

  test('iPhone answers every channel Android answers', () {
    const androidOnly = {
      'onset/floating-player',
      'onset/orientation',
      'onset/patches',
      'onset/updates',
    };
    Set<String> channels(List<String> folders, String extension) => {
      for (final folder in folders)
        for (final file in Directory(folder).listSync(recursive: true))
          if (file is File && file.path.endsWith(extension))
            for (final match in RegExp(
              r'"((?:onset/|puntito\.)[^"$\\]+)"',
            ).allMatches(file.readAsStringSync()))
              match[1]!,
    };

    final android = channels([
      'android/app/src/main/kotlin',
      'packages/simple_pip_mode/android/src/main',
    ], '.kt');
    final iphone = channels(['ios/Runner'], '.swift');

    expect(android, containsAll(['onset/network', 'puntito.simple_pip_mode']));
    expect(iphone, containsAll(android.difference(androidOnly)));
  });

  test('iPhone answers everything the app asks of a Chromecast', () {
    final asked = RegExp(r"_ask<[^(]+>\('(\w+)'")
        .allMatches(read('lib/services/cast_bridge.dart'))
        .map((match) => match[1]!)
        .toSet();
    final answered = RegExp(r'case "(\w+)":')
        .allMatches(read('ios/Runner/CastBridge.swift'))
        .map((match) => match[1]!)
        .toSet();

    expect(asked, containsAll(['connect', 'load', 'pause', 'play']));
    expect(answered, containsAll(asked));
  });

  test('Apple is told why the app reads its own settings', () {
    expect(
      read('ios/Runner/LocaleBridge.swift'),
      contains('UserDefaults.standard'),
    );
    expect(
      read('ios/Runner/PrivacyInfo.xcprivacy'),
      matches(
        RegExp(
          r'<string>NSPrivacyAccessedAPICategoryUserDefaults</string>\s*'
          r'<key>NSPrivacyAccessedAPITypeReasons</key>\s*'
          r'<array>\s*<string>CA92\.1</string>',
        ),
      ),
    );
  });

  test('a TestFlight build says which repository it comes from', () {
    expect(
      read('.github/workflows/testflight.yml'),
      contains(r'--dart-define=UPDATE_REPO="$GITHUB_REPOSITORY"'),
    );
  });

  test('sound and picture-in-picture may go on behind the lock screen', () {
    expect(
      read('ios/Runner/Info.plist'),
      matches(
        RegExp(
          r'<key>UIBackgroundModes</key>\s*<array>\s*<string>audio</string>',
        ),
      ),
    );
  });

  test('iPhone reads every player setting Android reads', () {
    Set<String> keys(String path, RegExp pattern) =>
        pattern.allMatches(read(path)).map((match) => match[1]!).toSet();

    final android = keys(
      'android/app/src/main/kotlin/app/onset/IvsTuning.kt',
      RegExp(r'args\["(\w+)"\]'),
    );
    final iphone = keys(
      'ios/Runner/IvsPlayer.swift',
      RegExp(r'args\?\["(\w+)"\]'),
    );

    expect(android, containsAll(['llMinBufferSec', 'speedUpCatchUp', 'vod']));
    expect(iphone, containsAll(android));
  });

  test('app_links alone opens links, and tapped notifications reach the '
      'app', () {
    expect(
      read('ios/Runner/Info.plist'),
      matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>')),
    );
    final delegate = read('ios/Runner/AppDelegate.swift');
    final set = delegate.indexOf(
      'UNUserNotificationCenter.current().delegate = self',
    );
    expect(set, isNonNegative);
    expect(set, lessThan(delegate.indexOf('return super.application(')));
  });

  test('iOS may run the live check, under the name the app gives it', () {
    final plist = read('ios/Runner/Info.plist');
    final name = RegExp(
      r"const _task = '([\w.]+)';",
    ).firstMatch(read('lib/services/go_live/go_live_worker.dart'))![1]!;

    expect(plist, contains('<string>fetch</string>'));
    expect(
      plist,
      matches(
        RegExp(
          r'<key>BGTaskSchedulerPermittedIdentifiers</key>\s*<array>\s*'
          '<string>$name</string>',
        ),
      ),
    );
    final delegate = read('ios/Runner/AppDelegate.swift');
    final registered = delegate.indexOf('withIdentifier: "$name"');
    expect(registered, isNonNegative);
    expect(registered, lessThan(delegate.indexOf('return super.application(')));
  });

  test('the login can be read while the phone is locked, everywhere the '
      'same way', () {
    final makers = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('FlutterSecureStorage('))
          file.path,
    ];
    expect(makers, ['lib/services/secure_storage.dart']);
    expect(read(makers.single), contains('KeychainAccessibility.first_unlock'));
  });

  test('a clip can be saved to the photos from the share sheet', () {
    expect(
      read('ios/Runner/Info.plist'),
      contains('<key>NSPhotoLibraryAddUsageDescription</key>'),
    );
  });

  test('looking for a Chromecast is explained, in French too', () {
    final plist = read('ios/Runner/Info.plist');
    expect(plist, contains('<string>_CC1AD845._googlecast._tcp</string>'));
    final french = read('ios/Runner/fr.lproj/InfoPlist.strings');
    for (final key in RegExp(
      r'<key>(NS\w+UsageDescription)</key>',
    ).allMatches(plist).map((match) => match[1]!)) {
      expect(french, contains('"$key" = "'), reason: key);
    }
  });
}
