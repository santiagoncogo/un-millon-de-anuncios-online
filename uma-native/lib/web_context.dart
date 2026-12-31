import 'package:flutter/foundation.dart';

export 'web_context_stub.dart' if (dart.library.js_interop) 'web_context_web.dart';

/// Fixed at build time. Neither the URL nor the server can select an installer channel.
const umaWindowsDesktop172 = kIsWeb && bool.fromEnvironment('UMA_WINDOWS_DESKTOP');
const umaBrowser172 = kIsWeb && !umaWindowsDesktop172;
const umaIndependentAndroid172 = !kIsWeb && bool.fromEnvironment('UMA_ANDROID_LAB');
