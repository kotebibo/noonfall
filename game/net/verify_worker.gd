extends SceneTree
## A persistent headless verifier (T-061): one Godot process re-runs log after log, so a busy Bell
## pays the engine's start once per worker, not once per run. server/src/net/workers.ts keeps one
## per core and hands each its jobs through its own folder:
##
##   godot --headless --path game -s res://net/verify_worker.gd -- --inbox <folder>
##
## The worker writes <folder>/ready once it is up, then waits for <folder>/job.json:
##   {"id": "<job>", "in": "<run.nfl>", "sheets": "<run.sheets.json>", "bellSeed": "<64 hex>" | "", "out": "<result.json>"}
## It re-runs the log exactly as resim.gd does (the same static `run`), writes the result to `out`
## (through a temporary file and a rename, so a reader never sees half of it), removes job.json
## and waits for the next. <folder>/stop ends it. A job that cannot be read is answered with
## {"error": ...} like resim.gd's.

const POLL_MSEC := 20

var _resim: GDScript = preload("res://sim/resim.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var inbox := ""
	for i in args.size() - 1:
		if args[i] == "--inbox":
			inbox = args[i + 1]
	if inbox.is_empty() or not DirAccess.dir_exists_absolute(inbox):
		printerr("verify_worker: --inbox <folder> is required")
		quit(2)
		return
	_write(inbox.path_join("ready"), str(OS.get_process_id()))
	var job_path := inbox.path_join("job.json")
	while not FileAccess.file_exists(inbox.path_join("stop")):
		if not FileAccess.file_exists(job_path):
			OS.delay_msec(POLL_MSEC)
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(job_path))
		DirAccess.remove_absolute(job_path)
		if not parsed is Dictionary or not (parsed as Dictionary).get("out") is String:
			continue
		var job: Dictionary = parsed
		var result: Dictionary = _resim.call("run", str(job.get("in", "")), str(job.get("sheets", "")), str(job.get("bellSeed", "")))
		result["job"] = str(job.get("id", ""))
		_write(str(job["out"]), JSON.stringify(result))
	quit(0)


## Writes `text` to `path` through `path`.tmp and a rename.
static func _write(path: String, text: String) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		printerr("verify_worker: cannot write " + tmp)
		return
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(tmp, path)
