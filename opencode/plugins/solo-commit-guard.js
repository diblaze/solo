// Runs solo's commit guard before shell commands that mention `git … commit`, as the PreToolUse hook
// does in Claude Code: a commit the guard refuses (exit 2) is replaced by a command that prints the
// guard's message and exits 2. Any other outcome, or any fault, leaves the command as it was. The guard
// runs under the first `bash` on PATH and needs Bash 4.4 and jq; without them every commit passes.
import { spawn } from "node:child_process"
import { existsSync } from "node:fs"
import { homedir } from "node:os"
import { dirname, join, resolve } from "node:path"
import { fileURLToPath } from "node:url"

const guard = join(dirname(fileURLToPath(import.meta.url)), "..", "skills", "solo-execute", "scripts", "commit-guard.sh")
// A leading ~ in workdir is the home directory, as OpenCode expands it. On Windows /c/… is Git Bash's C:/….
const drive = (p) => (process.platform === "win32" ? p.replace(/^\/([A-Za-z])(?=\/|$)/, "$1:/") : p)
const expand = (p) => (p === "~" ? homedir() : p.startsWith("~/") ? join(homedir(), p.slice(2)) : drive(p))
const quote = (s) => `'${s.replaceAll("'", `'\\''`)}'`
// Only a command naming git and then commit can be a git commit; the guard does the exact parsing.
const mayCommit = /\bgit\b[\s\S]*\bcommit\b/
// check <input>: the guard's exit status and stderr, or null when it cannot run or outlives its 10 s.
// Async, so a slow guard never blocks OpenCode's event loop.
const check = (input) =>
  new Promise((done) => {
    const child = spawn("bash", [guard], { stdio: ["pipe", "ignore", "pipe"], windowsHide: true })
    const timer = setTimeout(() => {
      child.kill("SIGKILL")
      done(null)
    }, 10_000)
    let stderr = ""
    child.stderr.setEncoding("utf8").on("data", (d) => (stderr += d))
    child.on("error", () => {
      clearTimeout(timer)
      done(null)
    })
    child.on("close", (status) => {
      clearTimeout(timer)
      done({ status, stderr })
    })
    child.stdin.on("error", () => {})
    child.stdin.end(input)
  })

export default {
  id: "solo-commit-guard",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", async (event) => {
      try {
        if (event.tool !== "shell" && event.tool !== "bash") return
        const command = event.input?.command
        if (typeof command !== "string" || !mayCommit.test(command) || !existsSync(guard)) return
        const cwd = resolve(ctx.location.directory, expand(event.input.workdir ?? event.input.cwd ?? "."))
        const input = JSON.stringify({ cwd, tool_name: "Bash", tool_input: { command } })
        const run = await check(input)
        if (run?.status !== 2) return
        event.input = { ...event.input, command: `printf '%s\\n' ${quote(run.stderr.trim())} >&2; exit 2` }
      } catch {
        // A guard that cannot run never blocks the command.
      }
    })
  },
}
