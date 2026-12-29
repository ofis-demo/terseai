// İkinci bilgisayar testi sarmalayıcısı: Windows'ta test.ps1'i çalıştırır, diğer işletim sistemlerinde atlar.
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

if (process.platform !== 'win32') {
  console.log('Windows dışı makine: kurulum testi atlandı.');
  process.exit(0);
}
const kok = dirname(fileURLToPath(import.meta.url));
const r = spawnSync('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', join(kok, 'test.ps1')], {
  stdio: 'inherit'
});
process.exit(typeof r.status === 'number' ? r.status : 1);
