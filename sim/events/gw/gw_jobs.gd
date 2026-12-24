class_name GwJobs
extends RefCounted

# Named pieces of work on the WorkerThreadPool for a run: the newest request under a name replaces a
# waiting one, results come back on the main thread in tick(), and nothing outlives settle() or stop().

var _live := {}      # name → {id, parts, out, done, stop}
var _next := {}      # name → [parts, work, done, kind]
static var _warm := {}           # the kinds of work that have run once
static var _first := Mutex.new()

## `work(i)` for i in 0…parts−1 on workers, then `done(results)` on the main thread. A request that
## finds its name busy waits for it, unless a newer one takes its place. `kind` names the path through the code:
## the first part of a new one runs alone, for the reason U.share gives.
func run(name: String, parts: int, work: Callable, done: Callable, kind := "") -> void:
	if kind == "": kind = name
	if _live.has(name):
		_live[name].stop = true
		_next[name] = [parts, work, done, kind]
		return
	var job := {"parts": parts, "out": [], "done": done, "stop": false}
	(job.out as Array).resize(parts)
	job.id = WorkerThreadPool.add_group_task(func(i: int):
		if job.stop: return
		_first.lock()
		var alone := not _warm.has(kind)
		if not alone: _first.unlock()
		job.out[i] = work.call(i)
		if alone:
			_warm[kind] = true
			_first.unlock(), parts, -1, false, "GW " + name)
	_live[name] = job

func busy(name: String) -> bool:
	return _live.has(name)

func any() -> bool:
	return not _live.is_empty()

## The share of a job's parts that are done, 1 when there is none.
func progress(name: String) -> float:
	if not _live.has(name): return 1.0
	return float(WorkerThreadPool.get_group_processed_element_count(_live[name].id)) / maxi(_live[name].parts, 1)

func tick() -> void:
	for name: String in _live.keys():
		if WorkerThreadPool.is_group_task_completed(_live[name].id): _adopt(name)

func _adopt(name: String) -> void:
	var job: Dictionary = _live[name]
	WorkerThreadPool.wait_for_group_task_completion(job.id)
	_live.erase(name)
	var next: Array = _next.get(name, [])
	_next.erase(name)
	if not next.is_empty(): run(name, next[0], next[1], next[2], next[3])
	# A result that was overtaken is stale, not wrong: it is dropped.
	if not job.stop: job.done.call(job.out)

## Wait for everything asked for, and what it asks for in turn.
func settle() -> void:
	while not _live.is_empty(): _adopt(_live.keys()[0])

## Drop what is waiting and wait for what has begun.
func stop() -> void:
	_next.clear()
	for name: String in _live:
		_live[name].stop = true
		WorkerThreadPool.wait_for_group_task_completion(_live[name].id)
	_live.clear()
