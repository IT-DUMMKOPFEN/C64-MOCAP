// macOS: ad hoc signieren, sonst startet die App auf Apple Silicon gar nicht. (Kein Entwicklerzertifikat vorhanden.)
const path = require('path'), { execFileSync } = require('child_process');
exports.default = async c => {
  if (c.electronPlatformName !== 'darwin') return;
  const app = path.join(c.appOutDir, c.packager.appInfo.productFilename + '.app');
  execFileSync('codesign', ['--force', '--deep', '--sign', '-', app], { stdio: 'inherit' });
  execFileSync('codesign', ['--verify', '--deep', '--strict', app], { stdio: 'inherit' });
};
