import 'package:dlna_dart/dlna.dart';

/// Normalize legacy Lebo control URLs so dlna_dart resolves them cleanly.
void normalizeLegacyDlnaControlUrls(DLNADevice device) {
  for (final service in device.info.serviceList) {
    final path = service['controlURL'];
    if (path is String && path.startsWith('./_urn:schemas-upnp-org:service:')) {
      service['controlURL'] = path.substring(2);
    }
  }
}
