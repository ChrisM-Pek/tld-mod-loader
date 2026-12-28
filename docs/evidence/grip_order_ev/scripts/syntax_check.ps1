
$ErrorActionPreference = 'Continue'
$tmp = 'C:\Users\Chris\AppData\Local\Temp\opencode\grip_order_check'
$godot = 'E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe'
$runner = @"
extends Node
func _ready() -> void:
	var ok := false
	var why := ""
	var has_modloader := get_node_or_null("/root/ModLoader") != null
	print("CHECK has_node(/root/ModLoader)=", has_modloader)
	var s: Resource = load("res://main.gd")
	if s == null:
		why = "load null"
	elif not (s is GDScript):
		why = "not GDScript"
	elif not (s as GDScript).can_instantiate():
		why = "can_instantiate=false"
	else:
		ok = true
	print("CHECK result ok=", ok, " why=", why)
	get_tree().quit(0 if ok else 1)
"@
Set-Content -LiteralPath (Join-Path $tmp 'check_runner.gd') -Value $runner -Encoding ASCII
$tscn = @"
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://check_runner.gd" id="1"]

[node name="Runner" type="Node"]
script = ExtResource("1")
"@
Set-Content -LiteralPath (Join-Path $tmp 'check_runner.tscn') -Value $tscn -Encoding ASCII
$proj = @"
config_version=5

[application]

config/name="grip_order_check"
run/main_scene="res://check_runner.tscn"

[autoload]

ModLoader="*res://mod_loader_stub.gd"
"@
Set-Content -LiteralPath (Join-Path $tmp 'project.godot') -Value $proj -Encoding ASCII
$raw = & $godot --headless --path $tmp 2>&1 | ForEach-Object { $_.ToString() }
Write-Output '--- raw runner output ---'
$raw | ForEach-Object { Write-Output $_ }
Write-Output ("--- exit code: " + $LASTEXITCODE + " ---")
