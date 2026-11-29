extends RefCounted

var sources := {}
var active := false
var toggle := false

func press(source: String) -> void:
	if sources.has(source):
		return
	var first := sources.is_empty()
	sources[source] = true
	if first:
		active = not active if toggle else true

func release(source: String) -> void:
	sources.erase(source)
	if sources.is_empty() and not toggle:
		active = false

func cancel() -> void:
	sources.clear()
	active = false
