import { describe, it, expect } from "vitest";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { parse } from "yaml";

const DIR = join(import.meta.dirname, "..", "..", "templates", "agents");

/** Claude Code silently skips an agent file that has no name or description. */
describe("agent templates", () => {
  it.each(readdirSync(DIR))("%s has the header Claude Code needs", (file) => {
    const header = readFileSync(join(DIR, file), "utf8").match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n/);
    const fields = parse(header?.[1] ?? "") as { name?: string; description?: string; tools?: string } | null;
    expect(fields?.name).toBe(file.replace(/\.md$/, ""));
    expect(fields?.description).toBeTruthy();
    expect(fields?.tools).toBeTruthy();
  });
});
