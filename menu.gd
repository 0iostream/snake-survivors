extends Control

# 菜单脚本：点击“开始游戏”按钮后切换到游戏场景

func _ready() -> void:
	# 让按钮默认获得焦点，按回车也可以开始
	$Center/VBox/StartButton.grab_focus()

func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
