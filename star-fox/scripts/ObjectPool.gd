class_name ObjectPool
extends Node

@export var object_scene: PackedScene
@export var pool_size: int = 10

var objects: Array[Node3D] = []
var available: int = 0


func _ready() -> void:
	if not object_scene:
		push_warning("ObjectPool '%s' sem object_scene atribuída." % name)
		return

	objects.resize(pool_size)
	for i in range(pool_size):
		var obj := object_scene.instantiate() as Node3D
		obj.process_mode = Node.PROCESS_MODE_DISABLED
		obj.hide()
		add_child(obj)
		if obj.has_method("on_despawn"):
			obj.on_despawn()
		objects[i] = obj
	available = pool_size


func get_from_pool() -> Node3D:
	if available <= 0:
		return null

	var obj := objects[0]
	available -= 1
	objects[0] = objects[available]
	objects[available] = null

	if obj:
		obj.show()
		obj.process_mode = Node.PROCESS_MODE_INHERIT
		if obj.has_method("on_spawn"):
			obj.on_spawn()

	return obj


func return_to_pool(obj: Node3D) -> void:
	if not obj or available >= pool_size:
		return

	# Evita inserir o mesmo nó duas vezes caso colisões/sinais disparem no mesmo frame
	for i in range(available):
		if objects[i] == obj:
			return

	if obj.has_method("on_despawn"):
		obj.on_despawn()

	obj.hide()
	objects[available] = obj
	available += 1
	# Desativar um corpo/área dentro de um callback de física (ex.: body_entered)
	# não é permitido, então o PROCESS_MODE_DISABLED é aplicado no fim do frame.
	_disable_if_pooled.call_deferred(obj)


func _disable_if_pooled(obj: Node3D) -> void:
	# Só desativa se o objeto ainda está na pool: ele pode ter sido
	# reutilizado por get_from_pool() no mesmo frame.
	for i in range(available):
		if objects[i] == obj:
			obj.process_mode = Node.PROCESS_MODE_DISABLED
			return
