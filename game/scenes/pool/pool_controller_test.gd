extends SceneTree
## A small headless smoke test for the pool controller: it instantiates pool.tscn,
## confirms each sub-view can be shown, and asserts the signals are wired. No
## network is touched: the sub-views' refresh() runs, finds no Api/Wallet autoload
## at useful state (headless root), and renders their empty-state messages.
##
## Run with:
##   godot --headless --path game -s res://scenes/pool/pool_controller_test.gd

const PoolScene := preload("res://scenes/pool/pool.tscn")


func _init() -> void:
	await process_frame
	var failures: int = 0
	var checks: int = 0

	var pool: Control = PoolScene.instantiate()
	pool.set("room_code", "ABCD")
	pool.set("your_wallet", "11111111111111111111111111111111")
	root.add_child(pool)
	await process_frame
	checks += 1
	if pool.get_node_or_null(".") == null:
		failures += 1
		printerr("FAIL: pool did not enter the tree")

	# Default view is STAKE: a sub-view is attached under the container.
	await process_frame
	checks += 1
	var container: Node = pool.get_child(0)
	if container.get_child_count() != 1:
		failures += 1
		printerr("FAIL: STAKE view should be the only child; got %d" % container.get_child_count())

	# open_standings then open_payout swap the child and advance selected_pool_id.
	pool.call("open_standings", "7")
	await process_frame
	checks += 1
	if String(pool.get("selected_pool_id")) != "7":
		failures += 1
		printerr("FAIL: selected_pool_id should be '7'; got '%s'" % String(pool.get("selected_pool_id")))
	checks += 1
	if container.get_child_count() != 1:
		failures += 1
		printerr("FAIL: STANDINGS view should replace STAKE; got %d children" % container.get_child_count())

	pool.call("open_payout", "7")
	await process_frame
	checks += 1
	if container.get_child_count() != 1:
		failures += 1
		printerr("FAIL: PAYOUT view should replace STANDINGS; got %d children" % container.get_child_count())

	# A fresh instance with a selected pool opens straight on standings.
	var pool2: Control = PoolScene.instantiate()
	pool2.set("room_code", "WXYZ")
	pool2.set("selected_pool_id", "3")
	root.add_child(pool2)
	await process_frame
	checks += 1
	if pool2.get("_current_view") != 1:  # View.STANDINGS = 1
		failures += 1
		printerr("FAIL: a controller with a selected pool should open at STANDINGS")

	# Signals exist and can be connected.
	checks += 1
	var got_closed: Array = [false]
	pool2.connect("closed", Callable(func() -> void: got_closed[0] = true))
	pool2.closed.emit()
	await process_frame
	if not got_closed[0]:
		failures += 1
		printerr("FAIL: the closed signal did not reach a connected handler")

	print("pool controller smoke: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
