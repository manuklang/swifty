// macOS: Ohne Signatur meldet Apple Silicon „App ist beschädigt". Ad-hoc-Signatur behebt das
// (es bleibt eine „nicht verifizierter Entwickler"-Warnung, die man per Rechtsklick > Öffnen bestätigt).
const { execFileSync } = require('child_process');
const path = require('path');

exports.default = async function (context) {
  if (context.electronPlatformName !== 'darwin') return;
  const app = path.join(context.appOutDir, `${context.packager.appInfo.productFilename}.app`);
  execFileSync('codesign', ['--force', '--deep', '--sign', '-', app], { stdio: 'inherit' });
  execFileSync('codesign', ['--verify', '--deep', '--strict', '--verbose=2', app], { stdio: 'inherit' });
};
