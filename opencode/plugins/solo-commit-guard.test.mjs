// node --test opencode/plugins/*.test.mjs: the plugin and commit-guard.sh laid out as installed, a fake ctx, throwaway repos.
import { test } from "node:test"
import assert from "node:assert/strict"
import childProcess, { execFileSync, spawnSync } from "node:child_process"
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { syncBuiltinESMExports } from "node:module"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath, pathToFileURL } from "node:url"

const here = dirname(fileURLToPath(import.meta.url))
const guard = join(here, "..", "..", "skills", "execute", "scripts", "commit-guard.sh")
for (const k of ["GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_PREFIX"]) delete process.env[k]

// install <withGuard>: a config dir holding the plugin, and the guard script where the installer puts it.
const install = (root, withGuard) => {
  mkdirSync(join(root, "plugins"), { recursive: true })
  copyFileSync(join(here, "solo-commit-guard.js"), join(root, "plugins", "solo-commit-guard.js"))
  if (withGuard) {
    const dir = join(root, "skills", "solo-execute", "scripts")
    mkdirSync(dir, { recursive: true })
    copyFileSync(guard, join(dir, "commit-guard.sh"))
  }
  return join(root, "plugins", "solo-commit-guard.js")
}

// repo <branch>: a repo on that branch with an approved change folder and code staged.
const repo = (root, branch) => {
  const r = join(root, "repo")
  const git = (...a) => execFileSync("git", ["-C", r, ...a])
  mkdirSync(join(r, "openspec", "changes", "x"), { recursive: true })
  git("init", "-q", "-b", branch)
  git("config", "user.email", "t@example.com")
  git("config", "user.name", "t")
  writeFileSync(join(r, "a.txt"), "x\n")
  git("add", "a.txt")
  git("commit", "-q", "-m", "init")
  writeFileSync(join(r, "openspec", "changes", "x", "proposal.md"), "# Proposal\n\nStatus: approved\nIssue: none\n")
  writeFileSync(join(r, "a.txt"), "y\n")
  git("add", "openspec", "a.txt")
  return r
}

// before <plugin> <dir> <input>: the shell tool input after the plugin's execute.before hook ran.
const before = async (plugin, dir, input, tool = "shell") => {
  const hooks = {}
  const { default: p } = await import(`${pathToFileURL(plugin)}?${Math.random()}`)
  await p.setup({ location: { directory: dir }, tool: { hook: async (name, cb) => void (hooks[name] = cb) } })
  const event = { tool, input: { ...input } }
  await hooks["execute.before"](event)
  return event.input
}

const scratch = () => {
  const root = mkdtempSync(join(tmpdir(), "solo-guard-"))
  process.env.GIT_CEILING_DIRECTORIES = root
  return root
}

test("Change commit on main refused in OpenCode", async () => {
  const root = scratch()
  try {
    const r = repo(root, "main")
    const out = await before(install(root, true), r, { command: "git commit -m m" })
    assert.notEqual(out.command, "git commit -m m")
    const run = spawnSync("bash", ["-c", out.command], { cwd: r, encoding: "utf8" })
    assert.equal(run.status, 2)
    assert.match(run.stderr, /commit-guard: .*git switch -c/)
    const sub = await before(install(root, true), root, { command: "git commit -m m", workdir: "repo" })
    assert.notEqual(sub.command, "git commit -m m")
    assert.equal(execFileSync("git", ["-C", r, "rev-list", "--count", "HEAD"], { encoding: "utf8" }).trim(), "1")
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

test("Home-relative workdir guarded in OpenCode", async () => {
  const root = scratch()
  // homedir() reads USERPROFILE on Windows and HOME elsewhere.
  const key = process.platform === "win32" ? "USERPROFILE" : "HOME"
  const home = process.env[key]
  try {
    const r = repo(root, "main")
    const plugin = install(root, true)
    const elsewhere = join(root, "plugins")
    for (const [h, workdir] of [[root, "~/repo"], [r, "~"]]) {
      process.env[key] = h
      const out = await before(plugin, elsewhere, { command: "git commit -m m", workdir })
      assert.notEqual(out.command, "git commit -m m", `workdir ${workdir} not expanded`)
    }
  } finally {
    process.env[key] = home
    rmSync(root, { recursive: true, force: true })
  }
})

test("Other commands pass in OpenCode", async () => {
  const root = scratch()
  try {
    const r = repo(root, "main")
    const plugin = install(root, true)
    assert.deepEqual(await before(plugin, r, { command: "git status" }), { command: "git status" })
    assert.deepEqual(await before(plugin, r, { command: "git commit -m m" }, "read"), { command: "git commit -m m" })
    execFileSync("git", ["-C", r, "switch", "-q", "-c", "feat/x"])
    assert.deepEqual(await before(plugin, r, { command: "git commit -m m" }), { command: "git commit -m m" })
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

test("OpenCode guard fault lets the command run", async () => {
  const root = scratch()
  try {
    const r = repo(root, "main")
    assert.deepEqual(await before(install(root, false), r, { command: "git commit -m m" }), { command: "git commit -m m" })
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

// slowGuard <root> <script>: the installed layout with commit-guard.sh replaced by <script>.
const slowGuard = (root, script) => {
  const plugin = install(root, true)
  writeFileSync(join(root, "skills", "solo-execute", "scripts", "commit-guard.sh"), script)
  return plugin
}

test("Guard starts only for a commit", async () => {
  const root = scratch()
  const { spawn } = childProcess
  const starts = []
  childProcess.spawn = (...a) => (starts.push(a[2]), spawn(...a))
  syncBuiltinESMExports()
  try {
    // This guard refuses all it is given, so a command left as written never reached it.
    const plugin = slowGuard(root, "echo 'commit-guard: refused' >&2\nexit 2\n")
    for (const command of ["ls -la", "npm test", "git status", "git log --oneline -5", "echo commit"]) {
      assert.deepEqual(await before(plugin, root, { command }), { command })
    }
    assert.equal(starts.length, 0)
    for (const command of ["git commit -m m", "git add -A && git commit -m m", "git -C 'a b' commit", "git \\\n  commit", "git 'commit'", "(git commit)"]) {
      assert.match((await before(plugin, root, { command })).command, /commit-guard: refused/, command)
    }
    assert.ok(starts.every((o) => o.windowsHide), "the guard would open a console window on Windows")
  } finally {
    childProcess.spawn = spawn
    syncBuiltinESMExports()
    rmSync(root, { recursive: true, force: true })
  }
})

test("Git Bash workdir guarded in OpenCode", { skip: process.platform !== "win32" }, async () => {
  const root = scratch()
  try {
    const r = repo(root, "main").replaceAll("\\", "/")
    const workdir = `/${r[0].toLowerCase()}${r.slice(2)}`
    const out = await before(install(root, true), join(root, "plugins"), { command: "git commit -m m", workdir })
    assert.notEqual(out.command, "git commit -m m")
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

test("Guard runs without blocking OpenCode", async () => {
  const root = scratch()
  try {
    const plugin = slowGuard(root, "sleep 0.5\necho 'commit-guard: refused' >&2\nexit 2\n")
    let ticked = false
    const timer = setTimeout(() => (ticked = true), 50)
    const out = await before(plugin, root, { command: "git commit -m m" })
    clearTimeout(timer)
    assert.ok(ticked, "the event loop was blocked while the guard ran")
    assert.match(out.command, /commit-guard: refused/)
    const crashed = slowGuard(root, "exit 1\n")
    assert.deepEqual(await before(crashed, root, { command: "git commit -m m" }), { command: "git commit -m m" })
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})

test("Guard that hangs lets the command run", async () => {
  const root = scratch()
  try {
    const plugin = slowGuard(root, "exec sleep 30\n")
    const start = Date.now()
    assert.deepEqual(await before(plugin, root, { command: "git commit -m m" }), { command: "git commit -m m" })
    assert.ok(Date.now() - start < 15_000, "the guard ran past its timeout")
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
})
