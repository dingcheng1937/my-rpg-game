extends RefCounted
## Disable the project's music autoload in this tool process only. Do this before
## the first frame, so even a one-frame validation job cannot leave audio playing.
static func silence(tree: SceneTree) -> void:
	var music := tree.root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music:
		music.autoplay = false
		music.stop()
		music.stream = null
	await tree.process_frame
