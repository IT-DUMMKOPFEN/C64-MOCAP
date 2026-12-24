// Linux: Startskript davor. Auf Systemen ohne nutzbare Sandbox (z. B. Ubuntu 24.04 ohne Installation) startet die App sonst nicht.
const fs = require('fs'), path = require('path');
exports.default = async c => {
  if (c.electronPlatformName !== 'linux') return;
  const p = path.join(c.appOutDir, 'c64-mocap'); fs.renameSync(p, p + '-bin');
  fs.writeFileSync(p, '#!/bin/sh\nd=$(dirname "$(readlink -f "$0")")\nif [ "$(id -u)" != 0 ] && { [ -u "$d/chrome-sandbox" ] || unshare -Ur true 2>/dev/null; }; then exec "$d/c64-mocap-bin" "$@"; fi\nexec "$d/c64-mocap-bin" --no-sandbox "$@"\n', { mode: 0o755 });
};
