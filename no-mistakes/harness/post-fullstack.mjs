// no-mistakes: splice ONE combined full-stack verdict header into BOTH PRs
// (the frontend repo's PR and the backend repo's PR), idempotently. Each sub-skill's
// per-repo DETAIL (screenshots / request-response-SQL) is posted separately by the
// sibling skills' own posters; this only writes the shared top-of-PR summary so a
// reviewer on either PR sees the whole-stack status.
//
// Usage:
//   node post-fullstack.mjs --run <id>   (reads ~/.no-mistakes/<id>/fullstack/results.json in the frontend layer's run)
//   node post-fullstack.mjs --results <results.json>
//   --print-command (with --run) validates the run's results, then prints the plain command that posts
//   it (stdout) and the allow rule that approves that command (stderr).
//
// results.json:
// {
//   "status": "BLOCKED", "reason": "<code>",   // only for a run that ends BLOCKED; PASS/FAIL come from the layers and cases
//   "intent": "<who supplied the checklist>",
//   "preview": { "namespace": "...", "apiHost": "...", "dbBranch": "<preview branch>", "feUrl": "<preview frontend URL>" },
//   "frontend": { "name": "<frontend app>", "repo": "owner/name", "pr": N, "revision": "<commit tested>", "status": "PASS|FAIL|BLOCKED", "detailUrl": "..." },
//   "backend":  { "name": "<backend app>", "repo": "owner/name", "pr": M, "revision": "<commit tested>", "status": "PASS|FAIL|BLOCKED", "detailUrl": "..." },
//   "roundtrip": [ { "name": "...", "pass": true } ]
// }
//
// Posts the same header to frontend.pr and backend.pr (whichever are present). A PR with
// no number is skipped. On gh failure for a target, writes summary.md and reports
// pr_post=<repo>:failed; the verdict is never lost.

import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { homedir } from 'node:os';

const MARK_START = '<!-- no-mistakes:start -->';
const MARK_END = '<!-- no-mistakes:end -->';
// Markers on lines of their own, so a marker quoted in the description's prose is never taken for one.
const MARK_REGION = /^[ \t]*<!-- no-mistakes:start -->[ \t]*\r?$[\s\S]*?^[ \t]*<!-- no-mistakes:end -->[ \t]*\r?$/m;

function die(m) { console.error(`[post-fullstack] ${m}`); process.exit(1); }
function arg(name) { const i = process.argv.indexOf(`--${name}`); return i !== -1 ? process.argv[i + 1] : undefined; }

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

const run = arg('run');
const printing = process.argv.includes('--print-command');
if (printing && arg('results')) die('--print-command takes --run, not --results');
const resultsPath = arg('results') ?? (run && join(runDirFor(run, '.no-mistakes'), 'fullstack', 'results.json'));
if (!resultsPath || !existsSync(resultsPath)) die(`required: --run <id> with ~/.no-mistakes/<id>/fullstack/results.json, or --results <results.json>${resultsPath ? ` (not found: ${resultsPath})` : ''}`);
if (printing && !run) die('--print-command needs --run <id>');
let r;
try { r = JSON.parse(readFileSync(resultsPath, 'utf8')); } catch (e) { die(`bad results json: ${e.message}`); }
const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
if (!isObject(r) || ['frontend', 'backend', 'preview'].some((k) => r[k] != null && !isObject(r[k]))
  || (r.roundtrip != null && !(Array.isArray(r.roundtrip) && r.roundtrip.every(isObject))))
  die('results must be an object, with frontend/backend/preview objects and roundtrip a list of {name, pass}');

const badge = (s) => (s === 'PASS' ? '✅ PASS' : s === 'FAIL' ? '❌ FAIL' : s === 'BLOCKED' ? '⚠️ BLOCKED' : (s || '—'));
const mark = (s) => (s === 'PASS' ? '✅' : s === 'FAIL' ? '❌' : s === 'BLOCKED' ? '⚠️' : '—');
// Escape the backslash FIRST, then the pipe — else a literal `\|` in input leaves
// the pipe unescaped and breaks the markdown table cell.
const esc = (s) => String(s ?? '').replace(/\\/g, '\\\\').replace(/\|/g, '\\|');

const fe = r.frontend || {};
const be = r.backend || {};
const pv = r.preview || {};
const rt = Array.isArray(r.roundtrip) ? r.roundtrip : [];
const rtPass = rt.filter((c) => c.pass).length;
if (r.overall != null) die('results take no "overall": PASS/FAIL come from the layers and round-trip cases; a run that ends BLOCKED sets "status": "BLOCKED" and its "reason"');
if (r.status != null && r.status !== 'BLOCKED') die('results.status only takes "BLOCKED"; PASS/FAIL come from the layers and round-trip cases');
if (r.status === 'BLOCKED' && !String(r.reason ?? '').trim()) die('a BLOCKED run needs results.reason, its §8 reason code');
if (rt.some((c) => typeof c.pass !== 'boolean')) die('results.roundtrip needs a boolean "pass" on each case');
const failed = fe.status === 'FAIL' || be.status === 'FAIL' || rtPass < rt.length;
const overall = failed ? 'FAIL' : (r.status === 'BLOCKED' || fe.status !== 'PASS' || be.status !== 'PASS') ? 'BLOCKED' : 'PASS';
const startsWithCommitSha = (v) => /^[0-9a-f]{7,40}\b/i.test(String(v ?? ''));
if (overall === 'PASS' && !(startsWithCommitSha(fe.revision) && startsWithCommitSha(be.revision))) die('a PASS needs results.frontend.revision and results.backend.revision to start with the commit each tested');
const overallNote = overall === 'BLOCKED' && r.status === 'BLOCKED' ? `reason=${r.reason}` : '';
const rtBadge = rt.length === 0 ? '—' : (rtPass === rt.length ? '✅' : '❌');

function detailCell(side) {
  if (side.detailUrl) return `[detail](${side.detailUrl})`;
  if (side.repo && side.pr) return `${side.repo}#${side.pr}`;
  return '—';
}

function buildHeader() {
  const lines = [];
  lines.push(`### no-mistakes: ${badge(overall)}${overallNote ? ` ${esc(overallNote)}` : ''}  (FE ${mark(fe.status)} · BE ${mark(be.status)} · round-trip ${rtBadge})`);
  lines.push(`**Verified at:** FE \`${fe.revision ?? '?'}\` · BE \`${be.revision ?? '?'}\`  ·  **Intent:** ${r.intent ?? 'unknown'}`);
  lines.push(`**Preview:** \`${pv.namespace ?? '?'}\`  ·  **API:** \`${pv.apiHost ?? '?'}\`  ·  **DB:** \`${pv.dbBranch ?? '?'}\``);
  if (pv.feUrl) lines.push(`**Open the preview UI →** ${pv.feUrl}  _(preview target; point-in-time)_`);
  lines.push('');
  lines.push('| Layer | PR | Result | Detail |');
  lines.push('| --- | --- | :---: | --- |');
  lines.push(`| Frontend (${esc(fe.name) || 'FE'}) | ${fe.pr ? '#' + fe.pr : '—'} | ${mark(fe.status)} | ${detailCell(fe)} |`);
  lines.push(`| Backend (${esc(be.name) || 'Backend'}) | ${be.pr ? '#' + be.pr : '—'} | ${mark(be.status)} | ${detailCell(be)} |`);
  if (rt.length) lines.push(`| Round-trip (UI→API→DB) | | ${rtBadge} | ${rtPass}/${rt.length} cases |`);
  lines.push('');
  if (rt.length) {
    for (const c of rt) lines.push(`- ${c.pass ? '✅' : '❌'} ${esc(c.name)}`);
    lines.push('');
  }
  return `${MARK_START}\n${lines.join('\n').replace(/<!--/g, '&lt;!--')}\n${MARK_END}`;
}

function spliceBody(body, block) {
  const b = body || '';
  if (MARK_REGION.test(b)) return b.replace(MARK_REGION, () => block);
  return b ? `${block}\n\n${b}` : block;
}

function gh(args) { return execFileSync('gh', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim(); }

// Render once before printing, so results the post would crash on stop here.
let header;
try { header = buildHeader(); } catch (e) { die(`results do not render: ${e.message}`); }
if (printing) printCommand(['--run', run]);
const targets = [fe, be].filter((s) => s.repo && s.pr);
if (targets.length === 0) {
  const f = join(dirname(resultsPath), 'summary.md');
  writeFileSync(f, header);
  console.log('pr_post=no-pr');
  console.log(`summary_file=${f}`);
  process.exit(0);
}

let anyFail = false;
const seen = new Set();
for (const t of targets) {
  const key = `${t.repo}#${t.pr}`;
  if (seen.has(key)) continue;            // FE and BE could theoretically be the same PR
  seen.add(key);
  try {
    const cur = gh(['pr', 'view', String(t.pr), '--repo', t.repo, '--json', 'body', '-q', '.body']);
    const f = join(dirname(resultsPath), `pr-body-${t.pr}.md`);
    writeFileSync(f, spliceBody(cur, header));
    gh(['pr', 'edit', String(t.pr), '--repo', t.repo, '--body-file', f]);
    console.log(`pr_post=${key}:spliced`);
  } catch (e) {
    anyFail = true;
    console.error(`[post-fullstack] ${key} failed: ${e.message.split('\n')[0]}`);
    console.log(`pr_post=${key}:failed`);
  }
}
const sf = join(dirname(resultsPath), 'summary.md');
writeFileSync(sf, header);
console.log(`summary_file=${sf}`);
process.exit(anyFail ? 1 : 0);
