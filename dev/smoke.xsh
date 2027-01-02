let result = run.capture --text xsh tests/smoke.xsh -- fixture
let golden = p"tests/smoke.json".read_text()?
exit 1 unless result.status.ok and result.stdout.trim() == golden.trim()
let rejected = run.capture --text xsh tests/smoke.xsh -- other
exit 1 unless rejected.status.exited_with(2) and rejected.stdout.trim() == "unsupported"

var help_text = ""
for option in ["-h", "--help"] {
  let help = run.capture --text xsh src/xts.xsh -- $option
  exit 1 unless help.status.ok and help.stderr == "" and help.stdout.starts_with("usage: xts ")
  exit 1 unless "\nMaintained by Joshua Li: https://github.com/laputa-systems/xts\n" in help.stdout
  exit 1 unless help.stdout.ends_with("/dotfiles/base/.agents/instructions/owned-tools.md\n")
  help_text = help.stdout
}
let misused = run.capture --text xsh src/xts.xsh -- check
exit 1 unless misused.status.exited_with(2) and "Maintained by" not in misused.stdout

# The version names the source revision embedded in the running xsh build.
let runtime = run.capture --text xsh --version
let revision = rx"^xsh [^ ]+ \(([0-9a-f]{40}(?:-dirty)?)\)\n$".captures(runtime.stdout)
let line = if revision.len() == 2 { f"xts 0.0.1 (xsh {revision[1]})" } else { "xts 0.0.1" }

# Redirected version output is one plain line.
let version = run.capture --text xsh src/xts.xsh -- --version
exit 1 unless version.status.ok and version.stderr == "" and version.stdout == f"{line}\n"
exit 1 unless "Maintained by" not in version.stdout

# A terminal ends the version output with the help's maintainer footer once.
let pty = unix.open_pty()?
defer unix.close_fd(pty.master)
defer unix.close_fd(pty.replica)
let ran = process.run(
  process.command_argv("xsh", ["xsh", "src/xts.xsh", "--", "--version"], stdout: fp"{pty.name}"),
)?
exit 1 unless ran.exited_with(0)
var written = b""
while "readable" in unix.poll_fd(pty.master, ["readable"], timeout_ms: 200)? {
  let chunk = unix.read_fd(pty.master, 8192)?
  break when chunk.is_empty()
  written = bytes.concat([written, chunk])
}
let shown = written.utf8()?.replace("\r\n", with: "\n")
exit 1 unless shown.starts_with(f"{line}\n")
let footer = shown.byte_slice(f"{line}\n".byte_len())
exit 1 unless footer.starts_with("Maintained by Joshua Li: https://github.com/laputa-systems/xts\n")
exit 1 unless footer.split("Maintained by Joshua Li:").len() == 2
exit 1 unless help_text.ends_with(footer)
