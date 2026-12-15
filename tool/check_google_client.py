"""Report whether the bundled Google configuration lists the release key."""
import json
from pathlib import Path

package = 'com.example.pennypilot'
release_sha1 = '29ff08e23b2f15d90e8e86c7a4109e35e90c2b0d'
configuration = json.loads(Path('android/app/google-services.json').read_text())
clients = (c.get('android_info', {}) for app in configuration.get('client', [])
           for c in app.get('oauth_client', []) if c.get('client_type') == 1)
if any(android.get('package_name') == package and
       android.get('certificate_hash', '').lower() == release_sha1 for android in clients):
    print('Google configuration lists the Android release certificate.')
else:
    # Google Cloud is authoritative. A downloaded JSON file can predate registration.
    print('::warning::Verify the Android OAuth client and release SHA-1 in Google Cloud. '
          'The bundled Google configuration does not list this signing key.')
