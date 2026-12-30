# 主菜单脚本 - 只用于MainScene.tscn
extends Control

var saved: RunState

func _ready() -> void:
	get_tree().paused = false
	theme = UIStyleFactory.meadow_theme()
	saved = RunSave.read()
	var resume: Button = $VBoxContainer/ResumeButton
	resume.visible = RunSave.exists()
	if resume.visible:
		$VBoxContainer/SpacerTop.custom_minimum_size.y = 12
		$VBoxContainer/SpacerBottom.custom_minimum_size.y = 0
		$VBoxContainer/StartButton.text = "开始新冒险"
		resume.disabled = not saved
		resume.text = "继续冒险    第 %d 层 · Lv.%d" % [saved.floor_index + 1, saved.player_data.level] if saved else "存档损坏或版本不兼容"
	UIStyleFactory.primary(resume if saved else $VBoxContainer/StartButton)

func _on_start_button_pressed() -> void:
	if RunSave.exists():
		UIStyleFactory.confirm(self, "开始新冒险会覆盖当前存档。确定重新开始吗？", _start)
	else:
		_start()

func _on_resume_pressed() -> void:
	if saved:
		_start(saved)

func _start(state: RunState = null) -> void:
	if RunSession.launch(get_tree(), state) != OK:
		$VBoxContainer/StartButton.text = "地图加载失败，点击重试"

func _on_help_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/HelpScene.tscn")

func _on_quit_button_pressed() -> void:
	get_tree().quit()
