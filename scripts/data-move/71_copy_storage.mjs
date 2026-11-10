// 71_copy_storage.mjs — copies every file 70_storage.sql mapped from the OLD project
// to the NEW one at <bucket>/<hub_id>/<old path>. Reads the old project, never
// writes to it. Idempotent: a file already at its new path is skipped.
//   OLD_SUPABASE_URL=... OLD_SERVICE_ROLE_KEY=... NEW_SUPABASE_URL=... NEW_SERVICE_ROLE_KEY=... \
//   node 71_copy_storage.mjs logs/<run>/storage_map.csv
// Also lists old files no row references (orphans.csv next to the map): they are
// not copied, since nothing in the app can reach them.
import { createClient } from '@supabase/supabase-js';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';

const PRODUCTION_REF = 'ozjxktxbzhkujavmzjrf';
const { OLD_SUPABASE_URL, OLD_SERVICE_ROLE_KEY, NEW_SUPABASE_URL, NEW_SERVICE_ROLE_KEY } = process.env;
const mapFile = process.argv[2];
if (!OLD_SUPABASE_URL || !OLD_SERVICE_ROLE_KEY || !NEW_SUPABASE_URL || !NEW_SERVICE_ROLE_KEY || !mapFile) {
  console.error('usage: OLD_SUPABASE_URL OLD_SERVICE_ROLE_KEY NEW_SUPABASE_URL NEW_SERVICE_ROLE_KEY node 71_copy_storage.mjs <storage_map.csv>');
  process.exit(2);
}
if (NEW_SUPABASE_URL.includes(PRODUCTION_REF)) {
  console.error('refusing: the target is the production project');
  process.exit(2);
}
if (OLD_SUPABASE_URL.replace(/\/$/, '') === NEW_SUPABASE_URL.replace(/\/$/, '')) {
  console.error('refusing: old and new are the same project');
  process.exit(2);
}

const opts = { auth: { persistSession: false, autoRefreshToken: false } };
const oldDb = createClient(OLD_SUPABASE_URL, OLD_SERVICE_ROLE_KEY, opts);
const newDb = createClient(NEW_SUPABASE_URL, NEW_SERVICE_ROLE_KEY, opts);

// CSV written by psql \copy ... csv header: bucket,old_path,new_path
function parseCsv(text) {
  const rows = [];
  let row = [], field = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (quoted) {
      if (ch === '"' && text[i + 1] === '"') { field += '"'; i++; }
      else if (ch === '"') quoted = false;
      else field += ch;
    } else if (ch === '"') quoted = true;
    else if (ch === ',') { row.push(field); field = ''; }
    else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && text[i + 1] === '\n') i++;
      row.push(field); field = '';
      if (row.some((f) => f !== '')) rows.push(row);
      row = [];
    } else field += ch;
  }
  if (field !== '' || row.length) { row.push(field); rows.push(row); }
  return rows;
}

// URLs hold the path as the browser encoded it; the storage API wants it decoded.
const decode = (p) => p.split('/').map((s) => { try { return decodeURIComponent(s); } catch { return s; } }).join('/');

const [header, ...lines] = parseCsv(readFileSync(mapFile, 'utf8'));
if (header.join(',') !== 'bucket,old_path,new_path') throw new Error(`unexpected header: ${header}`);
const jobs = lines.map(([bucket, oldPath, newPath]) => ({ bucket, from: decode(oldPath), to: decode(newPath) }));

let copied = 0, skipped = 0;
const failed = [];
async function copy(job) {
  const dl = await oldDb.storage.from(job.bucket).download(job.from);
  if (dl.error) { failed.push({ ...job, error: `download: ${dl.error.message}` }); return; }
  const up = await newDb.storage.from(job.bucket).upload(job.to, dl.data, {
    contentType: dl.data.type || undefined, upsert: false,
  });
  if (!up.error) { copied++; return; }
  if (/exists|duplicate/i.test(up.error.message)) { skipped++; return; }
  failed.push({ ...job, error: `upload: ${up.error.message}` });
}

const queue = [...jobs];
await Promise.all(Array.from({ length: 4 }, async () => {
  for (let job = queue.shift(); job; job = queue.shift()) await copy(job);
}));

// Orphans: old files that no row references
async function listAll(bucket, prefix = '') {
  const out = [];
  for (let offset = 0; ; offset += 1000) {
    const { data, error } = await oldDb.storage.from(bucket).list(prefix, { limit: 1000, offset });
    if (error) throw new Error(`list ${bucket}/${prefix}: ${error.message}`);
    for (const item of data) {
      const path = prefix ? `${prefix}/${item.name}` : item.name;
      if (item.id === null) out.push(...await listAll(bucket, path));   // a folder
      else out.push(path);
    }
    if (data.length < 1000) return out;
  }
}
const mapped = new Set(jobs.map((j) => `${j.bucket}/${j.from}`));
const { data: buckets, error: bErr } = await oldDb.storage.listBuckets();
if (bErr) throw new Error(`list buckets: ${bErr.message}`);
const orphans = [];
for (const b of buckets) {
  for (const path of await listAll(b.id)) if (!mapped.has(`${b.id}/${path}`)) orphans.push(`${b.id},${path}`);
}
writeFileSync(join(dirname(mapFile), 'orphans.csv'), ['bucket,path', ...orphans].join('\n') + '\n');

console.log(`copied ${copied}, already there ${skipped}, failed ${failed.length}, unreferenced old files ${orphans.length} (orphans.csv)`);
for (const f of failed) console.log(`✖ ${f.bucket}/${f.from} -> ${f.to}: ${f.error}`);
process.exit(failed.length ? 1 : 0);
