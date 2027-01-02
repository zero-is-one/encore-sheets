// Checks that every string is translated into every language.
//
//   node tool/l10n/check_translations.mjs [--since <tag>]
//
// Fails when a language lacks a string, lost one of its placeholders, or has
// a bare ' (gen_l10n takes it for an escape character). With --since it also
// lists, without failing, strings whose English changed after that tag while
// the translation stayed the same: only a reader can tell if it still fits.
// A release runs it first (.github/workflows/release.yml).
import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "../..");
const folder = "lib/l10n";
const template = "app_en.arb";
const onGitHub = process.env.GITHUB_ACTIONS === "true";

const args = process.argv.slice(2);
if (args.length && (args[0] !== "--since" || !args[1] || args.length > 2)) {
  console.error("Usage: check_translations.mjs [--since <tag>]");
  process.exit(2);
}
const since = args[1];

const read = (file) =>
  JSON.parse(readFileSync(join(root, folder, file), "utf8"));

/** The file as it was at [since], or null when it wasn't there yet. */
function readOld(file) {
  const git = (...a) =>
    execFileSync("git", a, {
      cwd: root,
      encoding: "utf8",
      maxBuffer: 64 * 1024 * 1024,
    });
  const path = `${folder}/${file}`;
  if (!git("ls-tree", "--name-only", since, "--", path).trim()) return null;
  return JSON.parse(git("show", `${since}:${path}`));
}

const english = read(template);
const keys = Object.keys(english).filter((key) => !key.startsWith("@"));
const files = readdirSync(join(root, folder))
  .filter((file) => /^app_\w+\.arb$/.test(file) && file !== template)
  .sort();
if (!files.length) throw new Error(`No translations in ${folder}`);

const uses = (text, name) => new RegExp(`\\{\\s*${name}\\s*[,}]`).test(text);

// Problem → key → languages, so one forgotten string is one line, not 24.
const missing = new Map();
const placeholders = new Map();
const quotes = new Map();
const outdated = new Map();
const add = (problem, key, language) =>
  problem.set(key, [...(problem.get(key) ?? []), language]);

const oldEnglish = since ? readOld(template) : null;
for (const file of files) {
  const language = file.slice("app_".length, -".arb".length);
  const arb = read(file);
  const old = oldEnglish ? readOld(file) : null;
  for (const key of keys) {
    const text = arb[key];
    if (typeof text !== "string" || (!text.trim() && english[key].trim())) {
      add(missing, key, language);
      continue;
    }
    const lost = Object.keys(english[`@${key}`]?.placeholders ?? {}).filter(
      (name) => uses(english[key], name) && !uses(text, name),
    );
    if (lost.length) {
      add(placeholders, key, `${language} {${lost.join("}, {")}}`);
    }
    if (text.includes("'")) add(quotes, key, language);
    if (
      old?.[key] === text &&
      key in oldEnglish &&
      oldEnglish[key] !== english[key]
    ) {
      add(outdated, key, language);
    }
  }
}

function report(level, title, problem) {
  if (!problem.size) return;
  const count = `${title}: ${problem.size}`;
  console.log(onGitHub ? `::${level}::${count} (see the log)` : `\n${count}`);
  for (const [key, languages] of problem) {
    const where =
      languages.length === files.length ? "every language" : languages.join(", ");
    console.log(`  ${key} (${where}): ${JSON.stringify(english[key])}`);
  }
}

report("error", "Strings not translated", missing);
report("error", "Translations that lost a placeholder", placeholders);
report("error", "Translations with a bare ' (use ’)", quotes);
report(
  "warning",
  `English changed since ${since}, translation didn't`,
  outdated,
);

if (missing.size || placeholders.size || quotes.size) {
  console.log("\nHow to translate them: lib/l10n/README.md");
  process.exit(1);
}
console.log(`\n${keys.length} strings, all in ${files.length} languages.`);
