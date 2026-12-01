// Prépare le dossier Android (permissions Internet + caméra, minSdk) pour l'app.
// Usage : node setup.js   (Flutter doit être installé et dans le PATH)
const { execSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const tmp = path.join('..', '_tmp_app');
execSync(`flutter create --org com.stockshop --project-name stockshop_app --platforms android "${tmp}"`, { stdio: 'inherit' });
fs.cpSync(path.join(tmp, 'android'), 'android', { recursive: true });
fs.rmSync(tmp, { recursive: true, force: true });

// 1) Manifest : permissions + HTTP en clair (nécessaire pour un serveur local en http://)
const manifestPath = path.join('android', 'app', 'src', 'main', 'AndroidManifest.xml');
let m = fs.readFileSync(manifestPath, 'utf8');
if (!m.includes('android.permission.INTERNET')) {
  m = m.replace('<application',
    '<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.CAMERA"/>\n    <application android:usesCleartextTraffic="true"');
  fs.writeFileSync(manifestPath, m);
}

// 2) minSdk 23 (requis par mobile_scanner et flutter_secure_storage)
for (const f of ['build.gradle', 'build.gradle.kts']) {
  const p = path.join('android', 'app', f);
  if (!fs.existsSync(p)) continue;
  let g = fs.readFileSync(p, 'utf8');
  g = g.replace(/minSdk\s*=\s*flutter\.minSdkVersion/, 'minSdk = 23').replace(/minSdkVersion\s+flutter\.minSdkVersion/, 'minSdkVersion 23');
  fs.writeFileSync(p, g);
}
console.log('\nAndroid prêt. Lancez : flutter pub get && flutter run');
