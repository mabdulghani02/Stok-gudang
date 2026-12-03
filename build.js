// Dijalankan Vercel saat build: membuat public/config.js dari environment variable.
const fs = require('fs');
const url = process.env.SUPABASE_URL;
const key = process.env.SUPABASE_ANON_KEY;
if (!url || !key) {
  console.error('Isi environment variable SUPABASE_URL dan SUPABASE_ANON_KEY di pengaturan proyek Vercel.');
  process.exit(1);
}
fs.writeFileSync('public/config.js', 'window.APP_CONFIG=' + JSON.stringify({ SB_URL: url, SB_KEY: key }) + ';\n');
console.log('public/config.js dibuat.');
