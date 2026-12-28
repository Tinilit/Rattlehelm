extends RefCounted
## The two participants can propose transfers in either direction. Nothing
## leaves a backpack until both players have confirmed the same revision.

const Pack := preload("res://game/guard_backpack.gd")
const INVITE_SECONDS := 25.0
const MENU_SECONDS := 120.0

var party
var first := 0
var second := 0
var opened := false
var session := 0
var revision := 0
var _offers := {}
var _ready := {}
var _remaining := 0.0


func _init(group) -> void:
	party = group
	party.exchange_requested.connect(command)
	party.roster_changed.connect(_roster_changed)


func active() -> bool:
	return first != 0


func advance(delta: float) -> void:
	if active():
		_remaining -= delta
		if _remaining <= 0:
			_close("Trade timed out")


func _roster_changed() -> void:
	if not active():
		return
	if not _alive(first) or (second != 0 and not _alive(second)):
		_close("Player left")
	else:
		_refresh()


func _alive(slot: int) -> bool:
	if slot == 1:
		return party.yard._health.player > 0
	return party.guests.has(slot) and party.guests[slot].health > 0


func _pack(slot: int) -> Pack:
	return party.yard.inventory.pack if slot == 1 else party.guests[slot].pack


func _begin(slot: int) -> void:
	var yard = party.yard
	if active():
		_send(slot, "Party trade in progress")
		return
	if party.menus.owner or not _alive(slot) or yard._stage.falling or yard.trade.visible or yard.equipment_stand.is_open() or yard._menu_navigation:
		_send(slot, "Trade unavailable right now")
		return
	if yard.inventory.visible:
		if slot != 1:
			_send(slot, "Host is using the backpack")
			return
		yard.inventory.close()
	yard._release_inputs(false)
	for hero in party.guests.values():
		party.reset_input(hero)
	first = slot
	session += 1
	revision = 0
	_remaining = MENU_SECONDS
	_pack(first).reconcile()
	_refresh()


func _close(message := "") -> void:
	var participants := [first, second]
	first = 0
	second = 0
	opened = false
	_offers.clear()
	_ready.clear()
	for id: int in participants:
		if id == 1 or party.guests.has(id):
			_send(id, message)
	for hero in party.guests.values():
		party.reset_input(hero)
	var yard = party.yard
	yard._refresh_loadout_picker()
	yard._refresh_controls()
	yard._refresh_passage()
	if yard._autoplay != null:
		yard._autoplay.resume()
	if party.bridge != null:
		party.bridge.trading(0, 0)


# Event layout [assigned slot, exchange, action, index, delta, session, revision].
func command(slot: int, event: Array) -> void:
	if event.size() != 7 or (slot != 1 and not party.guests.has(slot)):
		return
	var action: String = event[2]
	if action == "open":
		_begin(slot)
		return
	if not active() or (slot != first and slot != second):
		return
	if int(event[5]) != session:
		_send(slot, "Review the current trade")
		return
	if action == "cancel":
		_close("Trade cancelled" if second else "")
		return
	var index := int(event[3])
	if second == 0:
		if action == "invite" and index != first and _alive(index):
			second = index
			_remaining = INVITE_SECONDS
			_pack(second).reconcile()
			_refresh()
		return
	if not opened:
		if action == "accept" and slot == second:
			opened = true
			_offers = {first: {}, second: {}}
			_remaining = MENU_SECONDS
			_refresh()
		return
	if int(event[6]) != revision:
		_send(slot, "Review the current offer")
		return
	if action == "change" or action == "request":
		# The host resolves which bag owns this index. Clients never send
		# a target player ID or a destination item definition.
		var owner := slot if action == "change" else (second if slot == first else first)
		var pack := _pack(owner)
		if index < 0 or index >= pack.items.size():
			return
		var item := pack.items[index]
		var count := int(_offers[owner].get(index, 0)) + int(event[4])
		if count < 0 or count > item.available or Pack.is_base_outfit(item) or int(event[4]) == 0:
			return
		if count > 0:
			_offers[owner][index] = count
		else:
			_offers[owner].erase(index)
		_ready.clear()
		revision += 1
	elif action == "confirm":
		if _offers[first].is_empty() and _offers[second].is_empty():
			_send(slot, "Review the current offer")
			return
		_ready[slot] = true
		if _ready.size() == 2:
			_close("Trade complete" if _commit() else "Inventory changed. Trade cancelled")
			return
	else:
		return
	_remaining = MENU_SECONDS
	_refresh()


func _commit() -> bool:
	# All indices and amounts refer to host-owned catalogue entries. Check
	# both sides before debiting either. The backpack grows pages on demand.
	var transfers: Array[Dictionary] = []
	for id: int in [first, second]:
		if not _alive(id):
			return false
		var pack := _pack(id)
		pack.sync()
		for index: int in _offers[id]:
			if index < 0 or index >= pack.items.size():
				return false
			var item := pack.items[index]
			var count: int = _offers[id][index]
			if count < 1 or item.available < count or Pack.is_base_outfit(item):
				return false
			transfers.append({source = pack, index = index, count = count, kind = item.slot,
				item = item.id, destination = _pack(second if id == first else first)})
	for entry in transfers:
		entry.source.sell(entry.index, entry.count)
	for entry in transfers:
		entry.destination.collect(entry.item, entry.kind, entry.count)
	return true


func _detail(item: Dictionary) -> String:
	match item.slot:
		&"ammo": return item.fits
		&"resource": return "Crafting material"
		&"consumable": return item.description
	return Pack.equipment_stats(item)


func _rows(slot: int) -> Array:
	var rows := []
	var offer: Dictionary = _offers.get(slot, {})
	var pack := _pack(slot)
	for item in pack.items:
		if item.available <= 0 or Pack.is_base_outfit(item):
			continue
		var icon := "trade-icons/%s-%s.png" % [item.slot, item.id]
		rows.append([item.index, item.label, item.available, offer.get(item.index, 0), icon,
			item.grade, item.cell.x, item.cell.y, item.size.x, item.size.y, _detail(item), item.id == pack.quick_item])
	return rows


func state(slot: int) -> Dictionary:
	var data := {me = slot, phase = "closed", session = session, revision = revision}
	if not active() or (slot != first and slot != second):
		return data
	var other := second if first == slot else first
	data.other = other
	if not second:
		data.phase = "choose"
		data.players = []
		for id in range(1, 5):
			if slot != id and _alive(id):
				data.players.append(id)
	elif not opened:
		data.phase = "waiting" if slot == first else "invite"
		return data
	else:
		data.phase = "open"
		data.ready = _ready.has(slot)
		data.accepted = _ready.has(other)
		data.theirs = _rows(other)
	data.mine = _rows(slot)
	return data


func _send(slot: int, message := "") -> void:
	if party.bridge != null:
		var data := state(slot)
		data.message = message
		party.bridge.exchange(slot, JSON.stringify(data))


func _refresh() -> void:
	_send(first)
	if second:
		_send(second)
	if party.bridge != null:
		party.bridge.trading(first, second)
