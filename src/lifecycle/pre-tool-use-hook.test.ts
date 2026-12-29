import { describe, it, expect } from "vitest";
import { spawnSync } from "node:child_process";
import { join } from "node:path";

const HOOK = join(import.meta.dirname, "..", "..", "templates", "hooks", "PreToolUse.sh");

/** Claude Code only blocks a tool call when the hook exits 2. */
function exitCode(command: string, tool = "Bash", indent?: number): number | null {
  const input = JSON.stringify({ tool_name: tool, tool_input: { command } }, null, indent);
  return spawnSync("bash", [HOOK], { input }).status;
}

describe.skipIf(process.platform === "win32")("PreToolUse hook", () => {
  it.each([
    "rm -rf src",
    "rm -fr src",
    "rm -r -f src",
    "git reset --hard",
    "git reset HEAD~1 --hard",
    "git checkout -- src/a.ts",
    "git clean -fd",
    "git push origin main",
    "git push -u origin main",
    "git push --force origin master",
    "git push origin HEAD:main",
    'echo "done" && git reset --hard',
  ])("blocks %s", (command) => {
    expect(exitCode(command)).toBe(2);
    expect(exitCode(command, "Bash", 2)).toBe(2);
  });

  it.each([
    "ls",
    "npm test",
    "rm -rf .adp/worktrees/sprint-1",
    "rm file.txt",
    "git reset HEAD~1",
    "git checkout main",
    "git clean -n",
    "git push -u origin feat/main-nav",
    "git push origin feat/x && git checkout main",
  ])("allows %s", (command) => {
    expect(exitCode(command)).toBe(0);
    expect(exitCode(command, "Bash", 2)).toBe(0);
  });

  it("ignores other tools", () => {
    expect(exitCode("rm -rf src", "Read")).toBe(0);
  });
});
