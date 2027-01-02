type Edit = {name: Str, file: Str, page: Str, from: Str, to: Str}
type Marker = {page: Str, text: Str}

const assets_dir = "repomod/dependencies/assets"
const scripts = ["app", "search", "weight", "atlas", "lines", "stack"]
const pages = ["index.html", "repositories.html", "outdated.html", "world.html", "packages.html", "weight.html", "explore.html", "lines.html", "stack.html"]
const markers = [
  Marker(page: "index.html", text: "searchDeps \"serde\" 8 "),
  Marker(page: "outdated.html", text: "copied [\"fleet/repomod fix --rule"),
  Marker(page: "repositories.html", text: "effect scroll"),
  Marker(page: "world.html", text: "table more"),
  Marker(page: "world.html", text: "hash #ecosystem-"),
  Marker(page: "packages.html", text: "hash #pkg=pkg%3A"),
  Marker(page: "weight.html", text: "formatBytes 12345 \"12 kB\""),
  Marker(page: "weight.html", text: "hash #repo=laputa-systems/xsh"),
  Marker(page: "explore.html", text: "sigma new nodes 192 edges 10"),
  Marker(page: "explore.html", text: "reducers atlas inner click p0 "),
  Marker(page: "lines.html", text: "closure server dom"),
  Marker(page: "lines.html", text: "hash \"#closure=fleet\" dom"),
  Marker(page: "stack.html", text: "chip click laputa-systems/xsh dom"),
  Marker(page: "stack.html", text: "tie foundation dom"),
  Marker(page: "stack.html", text: "hash \"#repo=joshuarli/ctrs\" dom"),
]
const edits = [
  Edit(name: "the row after j", file: "app.js", page: "repositories.html", from: "Math.min(rows.length - 1, index + 1)", to: "Math.min(rows.length - 1, index + 2)"),
  Edit(name: "the copied label delay", file: "app.js", page: "outdated.html", from: "}, 1200);", to: "}, 1300);"),
  Edit(name: "the tip offset", file: "app.js", page: "index.html", from: "Math.min(x + 12,", to: "Math.min(x + 13,"),
  Edit(name: "the table filter", file: "app.js", page: "outdated.html", from: "toLowerCase().includes(text)", to: "toLowerCase().startsWith(text)"),
  Edit(name: "the search key", file: "app.js", page: "index.html", from: "event.key === \"/\" && !typing", to: "event.key === \"?\" && !typing"),
  Edit(name: "the result limit", file: "search.js", page: "index.html", from: "matches.length >= 40", to: "matches.length >= 41"),
  Edit(name: "the match test", file: "search.js", page: "index.html", from: "toLowerCase().includes(value)", to: "toLowerCase().startsWith(value)"),
  Edit(name: "the result order", file: "search.js", page: "index.html", from: "left.name.localeCompare(right.name)", to: "right.name.localeCompare(left.name)"),
  Edit(name: "the byte threshold", file: "weight.js", page: "weight.html", from: "if (value < 1000)", to: "if (value < 1001)"),
  Edit(name: "the byte unit", file: "weight.js", page: "weight.html", from: "amount /= 1000;", to: "amount /= 1024;"),
  Edit(name: "the byte rounding", file: "weight.js", page: "weight.html", from: "Math.floor(amount * 10 + 0.5) / 10 :", to: "Math.floor(amount * 10) / 10 :"),
  Edit(name: "the last language", file: "weight.js", page: "weight.html", from: "on && view.langs.length === 1", to: "on && view.langs.length === 2"),
  Edit(name: "the dev flag", file: "weight.js", page: "weight.html", from: "params.get(\"dev\") === \"1\"", to: "params.get(\"dev\") === \"2\""),
  Edit(name: "the exact edge size", file: "atlas.js", page: "explore.html", from: "edge.relation === \"direct\" ? 3.1 : 1.5", to: "edge.relation === \"direct\" ? 3.2 : 1.5"),
  Edit(name: "the repository node size", file: "atlas.js", page: "explore.html", from: "6 + 17 * Math.sqrt(total / maxRepoEdges)", to: "6 + 18 * Math.sqrt(total / maxRepoEdges)"),
  Edit(name: "cluster cell width", file: "atlas.js", page: "explore.html", from: "const cellX = 130;", to: "const cellX = 131;"),
  Edit(name: "the camera reset", file: "atlas.js", page: "explore.html", from: "duration: 260", to: "duration: 270"),
  Edit(name: "the lines headline", file: "lines.js", page: "lines.html", from: "count.format(code) + \" code lines in \"", to: "count.format(code) + \" lines in \""),
  Edit(name: "the stack highlight", file: "stack.js", page: "stack.html", from: "chip.classList.toggle(\"traced\", repo === name);", to: "chip.classList.toggle(\"traced\", repo !== name);"),
  Edit(name: "the stack tie toggle", file: "stack.js", page: "stack.html", from: "if (!shown.delete(tie)) { shown.add(tie); }", to: "if (!shown.has(tie)) { shown.add(tie); }"),
]
const pairs = [
  Edit(name: "a key that hides the search box and the same key on another letter", file: "app.js", page: "index.html", from: "document.addEventListener(\"keydown\", (event) => { if (event.key === \"j\") { document.querySelector(\"#search\").hidden = true; } });", to: "document.addEventListener(\"keydown\", (event) => { if (event.key === \"k\") { document.querySelector(\"#search\").hidden = true; } });"),
  Edit(name: "a timer of one delay and of another", file: "app.js", page: "index.html", from: "window.setTimeout(() => { document.body.dataset.x = \"1\"; }, 100);", to: "window.setTimeout(() => { document.body.dataset.x = \"1\"; }, 200);"),
  Edit(name: "a search that answers the query and one that answers it twice", file: "search.js", page: "index.html", from: "window.searchDeps = (query) => [{ purl: query, name: query, ecosystem: \"x\", label: query }];", to: "window.searchDeps = (query) => [{ purl: query + query, name: query, ecosystem: \"x\", label: query }];"),
]

guard args.len() == 3 else {
  print "usage: xsh dev/external/stuff-dashboard.xsh -- NODE STUFF DEPS"
  exit 2
}
let node = fp"{args[0]}"
let stuff = fp"{args[1]}"
let deps = fp"{args[2]}"
let sources = fp"{stuff}/{assets_dir}"
guard fp"{sources}/app.ts".exists() and fp"{sources}/atlas.js".exists() else {
  print "STUFF is not a stuff checkout"
  exit 2
}
guard fp"{deps}/node_modules/happy-dom/package.json".exists() else {
  print "DEPS has no node_modules/happy-dom: use the Tinyspy dependencies"
  exit 2
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let shipped_pages = fp"{root}/dashboard"
let rendered = run.capture --text --timeout=600s sh -c "cd \"\$1\" && exec fleet/xsh xsh/repomod/preview.xsh --out \"\$2\"" sh $stuff $shipped_pages
guard rendered.status.ok else {
  print "the frozen dashboard does not render"
  print $rendered.stdout
  workspace.close()
  exit 1
}

fp"{root}/emit".mkdir()
let emitted = run.capture --text xsh src/xts.xsh -- transpile --script $sources fp"{root}/emit" app.ts search.ts weight.ts atlas.ts lines.ts stack.ts
guard emitted.status.ok else {
  print "xts transpile --script does not emit the six dashboard scripts"
  print $emitted.stdout
  workspace.close()
  exit 1
}

for name in scripts {
  let same = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{root}/emit/{name}.js" fp"{sources}/{name}.js"
  guard same.status.ok else {
    print f"{name}.js: the XTS emit differs in its tokens from the committed emit of {name}.ts: {same.stdout}"
    workspace.close()
    exit 1
  }
}
print "transpile: app.ts, search.ts, weight.ts, atlas.ts, lines.ts and stack.ts emit the tokens of the committed .js files (layout and comments are not compared)"

let shipped_assets = fp"{shipped_pages}/assets"
for name in ["app", "weight", "atlas", "lines", "stack"] {
  guard fp"{shipped_assets}/{name}.js".read_text()? == fp"{sources}/{name}.js".read_text()? else {
    print f"{name}.js: the rendered dashboard does not ship the committed file"
    workspace.close()
    exit 1
  }
}
let dumped = rx"window\.DEPS_INDEX = ([^\n]*);\n".captures(fp"{shipped_assets}/search.js".read_text()?)
guard dumped.len() == 2 and fp"{sources}/search.js".read_text()?.replace("__DEPS_INDEX__", with: dumped[1]) == fp"{shipped_assets}/search.js".read_text()? else {
  print "search.js: the rendered dashboard does not ship the committed template with the index filled in"
  workspace.close()
  exit 1
}

proc variant(name: Str) [fs, process, error] -> Result[Path, Error] {
  let target = fp"{root}/{name}"
  let copied = run.capture --text cp -R $shipped_assets $target
  fail "cannot copy the rendered assets" unless copied.status.ok
  Ok(target)
}

proc install(target: Path, name: Str, text: Str) {
  fp"{target}/{name}.js".write(text.replace("__DEPS_INDEX__", with: dumped[1]))
}

let ours = variant("xts-assets")?
for name in scripts { install(ours, name, fp"{root}/emit/{name}.js".read_text()?) }

proc trace(assets: Path, page: Str) -> Str {
  let made = run.capture --text --timeout=300s $node dev/external/stuff-dashboard/harness.mjs $deps $shipped_pages $assets $page
  if made.status.ok { made.stdout } else { "FAILED " + made.stderr }
}

pure completed(output: Str) -> Bool {
  !output.starts_with("FAILED") and !rx"\nlines [0-9]+\n$".captures(output).is_empty()
}

var baselines: Map[Str] = {}
for page in pages {
  let theirs = trace(shipped_assets, page)
  let mine = trace(ours, page)
  guard !theirs.starts_with("FAILED") and theirs == mine else {
    print f"{page}: the XTS emit and the shipped scripts do not leave the same page states"
    print theirs.byte_slice(0, 400)
    workspace.close()
    exit 1
  }
  guard rx"\nlines ([0-9]+)\n".captures(mine).len() == 2 and (rx"\nlines ([0-9]+)\n".captures(mine)[1].parse_int() ?? 0) >= 60 and !("threw" in mine) else {
    print f"{page}: the page states are too few or a step threw"
    workspace.close()
    exit 1
  }
  baselines[page] = mine
}
for item in markers {
  guard item.text in baselines[item.page] else {
    print f"{item.page}: the page states miss a case the gate relies on: {item.text}"
    workspace.close()
    exit 1
  }
}
print f"dashboard: the XTS emit and the shipped scripts leave the same page states on {pages.len()} rendered pages"

var corrupted_count = 0
for item in edits {
  let text = fp"{root}/emit/{item.file}".read_text()?
  let corrupted = text.replace(item.from, with: item.to)
  guard corrupted != text else {
    print f"negative control: {item.file} does not contain the {item.name}: {item.from}"
    workspace.close()
    exit 1
  }
  let broken = variant(f"corrupt-{corrupted_count}")?
  for name in scripts { install(broken, name, fp"{root}/emit/{name}.js".read_text()?) }
  fp"{broken}/{item.file}".write(corrupted.replace("__DEPS_INDEX__", with: dumped[1]))
  let changed = trace(broken, item.page)
  guard completed(changed) and changed != baselines[item.page] else {
    print f"negative control: changing the {item.name} leaves the states of {item.page} unchanged or the harness did not finish"
    workspace.close()
    exit 1
  }
  corrupted_count += 1
}
print f"controls: {edits.len()} corrupted scripts each change the page states"

var pair_count = 0
for item in pairs {
  let left = variant(f"pair-left-{pair_count}")?
  let right = variant(f"pair-right-{pair_count}")?
  for name in scripts {
    install(left, name, fp"{root}/emit/{name}.js".read_text()?)
    install(right, name, fp"{root}/emit/{name}.js".read_text()?)
  }
  fp"{left}/{item.file}".write(item.from)
  fp"{right}/{item.file}".write(item.to)
  let first = trace(left, item.page)
  let second = trace(right, item.page)
  guard completed(first) and completed(second) and first != second else {
    print f"semantic control: the page states do not tell apart {item.name}"
    workspace.close()
    exit 1
  }
  pair_count += 1
}
print f"controls: the page states tell apart {pairs.len()} pairs of scripts that differ in meaning"
workspace.close()
