import 'package:flutter/foundation.dart';

import 'env.dart';

class AppConfig {
  static const String baseUrl = Env.baseUrl;
  static const String apiVersion = 'v1';
  static const String apiPath = '/api/$apiVersion';
  static String get fullApiUrl => '$baseUrl$apiPath';

  static const bool enableDebugTools = false;
  static const bool enableExplore = kDebugMode;

  /// The assistant's conversation (backend on staging since 2026-12-26); the
  /// backend's `assistant.enabled` flag can still pause it.
  static const bool enableAssistantChat = true;

  /// The assistant's mic (`VoiceDictation`). TODO(launch): before the store
  /// release, publish the privacy policy text on Apple's / Google's speech
  /// recognition and check both stores' privacy labels.
  static const bool enableAssistantVoice = true;

  /// The assistant's "+" (attachments; backend on staging since 2026-12-29).
  static const bool enableAssistantAttachments = true;

  /// Camera and Photos in that menu. TODO(launch): on for release once the
  /// backend's `/assistant/images` is deployed and the privacy policy names
  /// photos sent to the assistant.
  static const bool enableAssistantPhotos = kDebugMode;

  // Live, and the mailbox receives mail. TODO(launch): the two pages still
  // show interim "under review" copy until the final text goes up.
  static const String privacyPolicyUrl = 'https://uwearis.com/privacy';
  static const String termsOfServiceUrl = 'https://uwearis.com/terms';
  static const String supportEmail = 'support@uwearis.com';

  /// Open-Meteo's licence (CC BY 4.0) requires crediting it with a link.
  static const String weatherDataSourceUrl = 'https://open-meteo.com/';

  /// Named in the AI consent disclosure. Changing it changes who receives
  /// user data: bump `UserAcknowledgement.aiConsent`'s version in the same
  /// change so everyone is asked again.
  static const String aiProviderName = 'Google Gemini';

  /// Minimum age to add face/body reference photos; the Terms of Service and
  /// the App Store age rating must state the same age.
  static const int minimumAge = 13;
}
