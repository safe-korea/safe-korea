/// Consent (UMP) steps, kept free of the ads plugin so tests can drive them.
abstract class ConsentGateway {
  /// Refreshes consent information. May fail; the flow continues.
  Future<void> requestUpdate();

  /// Whether a consent form must be shown to this user now.
  Future<bool> formRequired();

  /// Loads the form without showing it; null when loading fails.
  Future<ConsentFormHandle?> loadForm();

  /// Whether ads may be requested (current or earlier consent).
  Future<bool> canRequestAds();
}

abstract class ConsentFormHandle {
  /// Shows the form and completes when the user dismisses it.
  Future<void> show();
  void dispose();
}

/// Runs Google's recommended order: update consent info, show the form only
/// if required, then ask whether ads may be requested.
///
/// [emergencyVisible] is checked before loading the form and again right
/// before showing it, because an alert, drill or first-run alert preview can
/// open while the form loads. If one is visible the form is skipped for this
/// session. Returns whether ads may be requested; never throws.
Future<bool> collectAdConsent(
  ConsentGateway gateway, {
  required bool Function() emergencyVisible,
}) async {
  try {
    await gateway.requestUpdate();
  } catch (_) {
    // A previous session's consent may still allow ads.
  }
  try {
    if (!emergencyVisible() && await gateway.formRequired()) {
      final form = await gateway.loadForm();
      if (form != null) {
        if (emergencyVisible()) {
          form.dispose();
        } else {
          await form.show();
        }
      }
    }
  } catch (_) {
    // A form failure never blocks the app.
  }
  try {
    return await gateway.canRequestAds();
  } catch (_) {
    return false;
  }
}
