extends Node
## Test automatique (option --test-pickup) : tente un ramassage trop loin, puis un ramassage
## à portée, affiche le résultat et quitte.


func _ready() -> void:
	get_tree().create_timer(15.0).timeout.connect(_timeout)
	await Net.started
	await get_tree().create_timer(1.0).timeout
	print("TEST pseudo=", Net.my_name, " joueurs=", Net.names.values())
	print("TEST deja pris a l'arrivee=", _sorted(Net.taken.keys()))

	var target := 0
	while Net.taken.has(target):
		target += 1
	var far := Net.item_defs.size() - 1

	Net.request_pickup(far)
	await get_tree().create_timer(0.5).timeout
	print("TEST objet lointain %d refuse=" % far, not Net.taken.has(far))

	var player: Node3D = get_tree().get_first_node_in_group("local_player")
	var pos: Vector3 = Net.item_defs[target]["pos"]
	player.global_position = Vector3(pos.x + 1.0, 0.2, pos.z)
	await get_tree().create_timer(0.5).timeout
	Net.request_pickup(target)
	await get_tree().create_timer(1.0).timeout
	print("TEST objet proche %d pris=" % target, Net.taken.has(target))
	print("TEST inventaire=", Net.inventory)
	get_tree().quit()


func _sorted(a: Array) -> Array:
	a.sort()
	return a


func _timeout() -> void:
	print("TEST ECHEC : pas de connexion en 15 s")
	get_tree().quit(1)
