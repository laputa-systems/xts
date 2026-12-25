##! Emit JSON Lines scanner-state transcripts (without parsing or timing).
##! Run from the project root: xsh dev/scanner-oracle.xsh [-- FILE...].
##! Default inputs are four controls, seven Tinyspy files and a lexical control. Each
##! source header precedes its ordered cursor observations. Contextual slash
##! and greater-than re-scans are exercised by controls; the file walk is the
##! same flat-template path as the Tinyspy benchmark, not a full parser.
use dev.scanner_oracle

let files = if args.is_empty() { p"tests/external/tinyspy/src".glob("**/*.ts")? } else { [fp"{arg}" for arg in args] }
if args.is_empty() { assert files.len() == 7, "missing or changed Tinyspy fixture set" }
let transcripts = scanner_oracle.corpus(files)?
for transcript in transcripts {
  let lines = scanner_oracle.lines(transcript)?
  for line in lines { print "${line}" }
}
