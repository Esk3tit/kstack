// no-mistakes harness: publish UI-verification evidence to a GitHub PR on TWO surfaces.
//
//   1. One idempotent GALLERY COMMENT (marker <!-- <marker>:gallery --> on its first line) holding the
//      screenshots + clips as native GitHub attachments (`gh pr comment --attach`) and the visual findings.
//   2. A COMPACT BODY BLOCK (<!-- <marker>:start --> … <!-- <marker>:end -->) spliced at the TOP of the
//      PR description: verdict, tested revision, coverage gaps, scenario table, how-to-test checklist.
//      No media URLs, so the squash-merge message (pre-filled from the body) stays clean.
//   The author's existing body is preserved.
//
// Usage:
//   node post-evidence.mjs --pr <N> --run <id> --repo owner/name [--marker <name>]
//   node post-evidence.mjs --pr <N> --run-dir <dir> --results <results.json> [--repo owner/name] [--marker <name>]
//   --print-command (with --run, plus --pr and --repo when the PR is open) validates the run as a post
//   would, then prints the plain command that posts it (stdout) and the allow rule that approves it (stderr).
//
// results.json:
//   { revision, intentSource, status?:"BLOCKED", previewUrl?, gaps?:[string], setup?:markdown,
//     cases:[{name, pass, observed?, evidence?:file|[file], before?:file|[file]}],
//     findings:[{severity,screen,viewport,issue,evidence?}], howToTest?:[{action, expect}] }
//   evidence/before = plain media basenames ([A-Za-z0-9_.-], png/jpg/gif/webp/mp4/webm/mov) in --run-dir;
//   only these are published, and a missing one aborts before anything is posted.
//   The verdict is FAIL when a case failed, else BLOCKED when status says so (reason in gaps), else PASS.
//
// Posting is all-or-nothing: on any failure the new gallery is removed and the PR left as it was.
// Prints pr_post=spliced | failed | no-pr; on failed / no-pr the assembled markdown (local media paths)
// goes to <run-dir>/summary.md and the exit is non-zero — the verdict is never lost.

import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync, existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { homedir } from 'node:os';

function die(msg) { console.error(`[post-evidence] ${msg}`); process.exit(1); }

// --run <id> names a run dir under this poster's root, so the post command holds no path but its own.
const RUN_ID = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;
function runDirFor(id, root) {
  if (!RUN_ID.test(id)) die(`--run takes a run id such as 20261112-010700-4242, not: ${id}`);
  return join(homedir(), root, id);
}
// Allow rules match the command as text, so each word is bare unless the shell would read it otherwise.
const shellWord = (s) => (/^[\w@%+=:,./-]+$/.test(s) ? s : `'${s.replace(/'/g, `'\\''`)}'`);
function printCommand(words) {
  console.log(['node', process.argv[1], ...words].map(shellWord).join(' '));
  console.error(`allow rule: Bash(node ${shellWord(process.argv[1])}:*)`);
  process.exit(0);
}

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i !== -1 && process.argv[i + 1] ? process.argv[i + 1] : fallback;
}

const pr = arg('pr');
const run = arg('run');
const marker = arg('marker', 'no-mistakes-frontend');
const RUN_ROOTS = { 'no-mistakes-frontend': '.no-mistakes', 'no-mistakes-a11y': '.no-mistakes-a11y' };
const printing = process.argv.includes('--print-command');
if (printing && (arg('run-dir') || arg('results'))) die('--print-command takes --run, not --run-dir or --results');
if (run && !arg('run-dir') && !RUN_ROOTS[marker]) die(`--run knows no run root for marker ${marker}; pass --run-dir and --results`);
const runDir = arg('run-dir') ?? (run && runDirFor(run, RUN_ROOTS[marker]));
const resultsPath = arg('results') ?? (runDir && join(runDir, 'results.json'));
let repo = arg('repo');

if (!runDir || !resultsPath) die('required: --run <id>, or --run-dir <dir> --results <results.json>');
if (!existsSync(runDir)) die(`run-dir not found: ${runDir}`);
if (!existsSync(resultsPath)) die(`results not found: ${resultsPath}`);
if (printing && (!run || (pr && (!/^\d+$/.test(pr) || !repo)) || (repo && !/^[\w.-]+\/[\w.-]+$/.test(repo))))
  die('--print-command needs --run <id>, plus --pr <N> --repo owner/name when the PR is open');

let results;
try { results = JSON.parse(readFileSync(resultsPath, 'utf8')); }
catch (e) { die(`could not parse results json: ${e.message}`); }
const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
if (!isObject(results)) die('results json must be an object');

const MARKER_START = `<!-- ${marker}:start -->`;
const MARKER_END = `<!-- ${marker}:end -->`;
const MARKER_GALLERY = `<!-- ${marker}:gallery -->`;
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// Markers on lines of their own, so a marker quoted in the description's prose is never taken for one.
const MARKER_REGION = new RegExp(`^[ \\t]*${escapeRe(MARKER_START)}[ \\t]*\\r?$[\\s\\S]*?^[ \\t]*${escapeRe(MARKER_END)}[ \\t]*\\r?$`, 'm');

function gh(args, opts = {}) {
  return execFileSync('gh', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], ...opts }).trim();
}

const IMAGE = /\.(png|jpe?g|gif|webp)$/i;
const VIDEO = /\.(mp4|webm|mov)$/i;
const cases = Array.isArray(results.cases) ? results.cases : [];
if (results.status != null && results.status !== 'BLOCKED') die('results.status only takes "BLOCKED"; PASS/FAIL come from the cases');
const blocked = results.status === 'BLOCKED';
if ((!cases.length && !blocked) || cases.some((c) => typeof c?.pass !== 'boolean'))
  die('results.cases must be non-empty (unless BLOCKED), each with a boolean "pass"');
const status = cases.some((c) => !c.pass) ? 'FAIL' : blocked ? 'BLOCKED' : 'PASS';
if (status === 'PASS' && !/^[0-9a-f]{7,40}\b/i.test(String(results.revision ?? ''))) die('a PASS needs results.revision to start with the tested commit SHA');
const findings = Array.isArray(results.findings) ? results.findings : [];
if (!findings.every(isObject)) die('results.findings must be a list of objects');
const list = (v) => (Array.isArray(v) ? v : v ? [v] : []);
// Only captures a case or finding names are published; anything else in the run dir stays local.
const media = [...new Set([...cases.flatMap((c) => [...list(c.before), ...list(c.evidence)]),
  ...findings.flatMap((f) => list(f.evidence))])];
const present = new Set(readdirSync(runDir));
// gh --attach reads '#' as the alt-text separator and markdown links break on spaces, so names stay plain.
const unusable = media.filter((f) => !present.has(f) || !(IMAGE.test(f) || VIDEO.test(f)) || !/^[\w.-]+$/.test(f));
if (unusable.length) die(`evidence must be a plain-named image/video in --run-dir: ${unusable.join(', ')}`);
const cell = (s) => String(s ?? '').replace(/\\/g, '\\\\').replace(/\|/g, '\\|').replace(/\n/g, ' ');

function findingsLines() {
  if (findings.length === 0) return ['_none reported_'];
  return findings.flatMap((f) => {
    const where = [f.screen, f.viewport].filter(Boolean).join(' / ');
    const line = `- **${f.severity ?? 'info'}**${where ? ` (${where})` : ''}: ${f.issue ?? ''}`;
    return list(f.evidence).length ? [line, '', ...mediaBlock(list(f.evidence))] : [line];
  });
}

// gh rewrites each `./<file>` reference to its uploaded attachment URL. Video must sit in its own
// paragraph (never a table cell) to render as a player.
function mediaBlock(files) {
  const out = [];
  for (const f of files) out.push(VIDEO.test(f) ? `![](./${f})` : `![${f}](./${f})`, '');
  return out;
}

function buildGallery() {
  const lines = [MARKER_GALLERY, `### ${marker} — screenshots and clips`, ''];
  for (const c of cases) {
    const after = list(c.evidence);
    const before = list(c.before);
    if (after.length === 0 && before.length === 0) continue;
    lines.push(`#### ${c.pass ? '✅' : '❌'} ${c.name ?? ''}`, '');
    const beforeImgs = before.filter((f) => IMAGE.test(f));
    const afterImgs = after.filter((f) => IMAGE.test(f));
    if (beforeImgs.length && afterImgs.length) {
      lines.push('| Before | After |', '| --- | --- |');
      for (let i = 0; i < Math.max(beforeImgs.length, afterImgs.length); i++) {
        const b = beforeImgs[i] ? `![${beforeImgs[i]}](./${beforeImgs[i]})` : '';
        const a = afterImgs[i] ? `![${afterImgs[i]}](./${afterImgs[i]})` : '';
        lines.push(`| ${b} | ${a} |`);
      }
      lines.push('');
      for (const [label, files] of [['Before', before], ['After', after]]) {
        const clips = files.filter((f) => VIDEO.test(f));
        if (clips.length) lines.push(`**${label}**`, '', ...mediaBlock(clips));
      }
    } else {
      if (before.length) lines.push('**Before**', '', ...mediaBlock(before));
      if (before.length && after.length) lines.push('**After**', '');
      lines.push(...mediaBlock(after));
    }
  }
  lines.push('**Findings:**', ...findingsLines(), '');
  return lines.join('\n');
}

function buildBodyBlock({ galleryUrl, headSha }) {
  const revision = String(results.revision ?? 'unknown');
  const badge = { PASS: '✅ PASS', FAIL: '❌ FAIL', BLOCKED: '⛔ BLOCKED' }[status];
  const gaps = Array.isArray(results.gaps) ? results.gaps : [];
  const howTo = Array.isArray(results.howToTest) ? results.howToTest : [];

  const lines = [`### ${marker}: ${badge}`];
  lines.push(`**Verified at:** \`${revision}\`  ·  **Intent:** ${results.intentSource ?? 'unknown'}`);
  const testedSha = (revision.match(/^[0-9a-f]{7,40}/i) || [])[0];
  if (headSha && testedSha && !headSha.startsWith(testedSha.toLowerCase())) {
    lines.push('', '> [!WARNING]', `> The PR head is now \`${headSha.slice(0, 7)}\`. This verdict is for \`${testedSha.slice(0, 7)}\`. Re-run to refresh it.`);
  }
  if (gaps.length) lines.push('', '**Not covered:**', ...gaps.map((g) => `- ${g}`));
  if (results.previewUrl) lines.push('', `**Open the preview UI →** ${results.previewUrl}  _(preview target; point-in-time)_`);

  const hasObserved = cases.some((c) => c.observed);
  lines.push('', hasObserved ? '| Scenario | Result | Observed | Evidence |' : '| Scenario | Result | Evidence |');
  lines.push(hasObserved ? '| --- | :---: | --- | --- |' : '| --- | :---: | --- |');
  for (const c of cases) {
    const n = list(c.evidence).length + list(c.before).length;
    const ev = n && galleryUrl ? `[📸 ${n} capture${n > 1 ? 's' : ''}](${galleryUrl})` : '—';
    const row = [cell(c.name), c.pass ? '✅' : '❌', ...(hasObserved ? [cell(c.observed) || '—'] : []), ev];
    lines.push(`| ${row.join(' | ')} |`);
  }
  lines.push('', findings.length === 0 ? '**Visual findings:** none reported' : `**Visual:** ${findings.length} finding(s) — see gallery ↓`);

  if (howTo.length) {
    lines.push('', '**How to test**');
    for (const t of howTo) lines.push(`- [ ] ${t.action ?? ''}${t.expect ? ` → ${t.expect}` : ''}`);
  }
  if (results.setup) lines.push('', '<details><summary>Setup and commands</summary>', '', String(results.setup), '', '</details>');
  if (galleryUrl) lines.push('', `🖼 **Screenshots and clips →** ${galleryUrl}`);
  // Escaped so no result text can forge the end marker the next splice looks for.
  return `${MARKER_START}\n${lines.join('\n').replace(/<!--/g, '&lt;!--')}\n${MARKER_END}`;
}

function spliceIntoBody(currentBody, block) {
  const body = currentBody || '';
  if (MARKER_REGION.test(body)) return body.replace(MARKER_REGION, () => block);
  return body ? `${block}\n\n${body}` : block;
}

// Render once before printing, so results the post would crash on stop here.
let galleryBody;
try { galleryBody = media.length || findings.length ? buildGallery() : null; buildBodyBlock({}); }
catch (e) { die(`results do not render: ${e.message}`); }
if (printing) printCommand([...(pr ? ['--pr', pr] : []), '--run', run, ...(repo ? ['--repo', repo] : []),
  ...(marker === 'no-mistakes-frontend' ? [] : ['--marker', marker])]);

const summaryFile = join(runDir, 'summary.md');
function persistAndExit(prPost, ctx = {}) {
  const parts = [buildBodyBlock(ctx)];
  if (galleryBody) parts.push(galleryBody);
  try { writeFileSync(summaryFile, parts.join('\n\n')); }
  catch (e) { console.error(`[post-evidence] could not write ${summaryFile}: ${e.message}`); }
  console.log(`pr_post=${prPost}`);
  console.log(`summary_file=${summaryFile}`);
  process.exit(1);
}

if (!pr) persistAndExit('no-pr');
if (!repo) { try { repo = gh(['repo', 'view', '--json', 'nameWithOwner', '-q', '.nameWithOwner']); } catch {} }
if (!repo) die('could not determine --repo (owner/name)');

const firstLine = (e) => (String(e.stderr || '').trim() || e.message).split('\n')[0];

function galleryComments() {
  const raw = gh(['api', '--paginate', `/repos/${repo}/issues/${pr}/comments`, '-q',
    `.[] | select(.body | startswith("${MARKER_GALLERY}")) | .id`]);
  return raw ? raw.split('\n').filter(Boolean) : [];
}

// Returns the ids it could not delete.
function deleteComments(ids) {
  return ids.filter((id) => {
    try { gh(['api', '--method', 'DELETE', `/repos/${repo}/issues/comments/${id}`]); return false; }
    catch (e) { console.error(`[post-evidence] could not delete gallery comment ${id}: ${firstLine(e)}`); return true; }
  });
}

// Posts the gallery and proves every ./<file> reference became an uploaded URL; on any failure it removes
// its own comment and throws. gh exits non-zero on a partial upload but still posts and prints the URL.
function postGallery() {
  writeFileSync(join(runDir, 'nm-gallery.md'), galleryBody);
  let url;
  try {
    url = gh(['pr', 'comment', pr, '--repo', repo, '--body-file', 'nm-gallery.md',
      ...media.flatMap((f) => ['--attach', `./${f}`])], { cwd: runDir });
  } catch (e) {
    const posted = (String(e.stdout || '').match(/issuecomment-(\d+)/) || [])[1];
    if (posted) deleteComments([posted]);
    throw new Error(`media upload failed: ${firstLine(e)}`);
  }
  const id = (url.match(/issuecomment-(\d+)/) || [])[1];
  try {
    const body = gh(['api', `/repos/${repo}/issues/comments/${id}`, '-q', '.body']);
    const missing = media.filter((f) => body.includes(`(./${f})`));
    if (missing.length) throw new Error(`not uploaded: ${missing.join(', ')}`);
  } catch (e) {
    deleteComments([id]);
    throw e;
  }
  return { url, id };
}

let previous = [];
let gallery = null;
let headSha = null;
try {
  previous = galleryComments();
  if (galleryBody) gallery = postGallery();
  // Read the body at the last moment: the upload can take a while and the author may edit meanwhile.
  const view = JSON.parse(gh(['pr', 'view', pr, '--repo', repo, '--json', 'body,headRefOid']));
  headSha = view.headRefOid;
  const bodyFile = join(runDir, 'pr-body.md');
  writeFileSync(bodyFile, spliceIntoBody(view.body, buildBodyBlock({ galleryUrl: gallery?.url, headSha })));
  gh(['pr', 'edit', pr, '--repo', repo, '--body-file', bodyFile]);
} catch (e) {
  console.error(`[post-evidence] ${firstLine(e)}; the PR is unchanged`);
  if (gallery) deleteComments([gallery.id]);
  persistAndExit('failed', { headSha });
}

const stale = deleteComments(previous);
if (stale.length) console.error(`[post-evidence] old galleries still on the PR: ${stale.join(', ')}`);
console.log('pr_post=spliced');
console.log(`pr=${pr} repo=${repo} media=${media.length} gallery_url=${gallery?.url ?? '-'}`);
