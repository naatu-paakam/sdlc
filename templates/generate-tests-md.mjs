#!/usr/bin/env node
// Generates TESTS.md from the TC- test titles in e2e/*.spec.ts, grouped by spec file.
// Usage: node scripts/generate-tests-md.mjs   (add "tests:index": "node scripts/generate-tests-md.mjs" to package.json)
// Run it in the same commit that adds or renames tests.
import fs from "node:fs";
import path from "node:path";

const dir = "e2e";
const files = fs.readdirSync(dir).filter(f => f.endsWith(".spec.ts")).sort();
const titleRe = /test(?:\.(?:only|skip|fixme))?\(\s*(["'`])(TC-[\s\S]*?)\1\s*,/g;

let total = 0;
const sections = [];
for (const f of files) {
  const src = fs.readFileSync(path.join(dir, f), "utf8");
  const titles = [...src.matchAll(titleRe)].map(m => m[2].replace(/\s+/g, " ").trim());
  if (!titles.length) continue;
  total += titles.length;
  sections.push(`## ${f.replace(/\.spec\.ts$/, "")}\n` + titles.map(t => `- ${t}`).join("\n"));
}

const date = new Date().toISOString().slice(0, 10);
const out = `# TC- Test Case Index\n\nAuto-generated from e2e/\\*.spec.ts — ${date} — ${total} test cases\n\n${sections.join("\n\n")}\n`;
fs.writeFileSync("TESTS.md", out);
console.log(`TESTS.md: ${total} test cases in ${sections.length} files`);
