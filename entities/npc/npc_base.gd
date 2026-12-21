@tool
extends StaticBody2D
class_name NPCBase
## Reusable Y-sorted NPC entity with customizable placeholder visuals,
## proximity interaction prompt, and conditional DialogueData support.

const PlayerScript = preload("res://entities/player/player.gd")
const DialogueDataScript = preload("res://entities/npc/dialogue/dialogue_data.gd")
const DialogueNodeScript = preload("res://entities/npc/dialogue/dialogue_node.gd")
const DialogueChoiceScript = preload("res://entities/npc/dialogue/dialogue_choice.gd")
const DialogueUIScript = preload("res://ui/dialogue_ui.gd")
const NPCIntroDataScript = preload("res://entities/npc/npc_intro_data.gd")
const NPCIntroOverlayScript = preload("res://ui/overlays/npc_intro_overlay.gd")
const QuestDataScript = preload("res://quests/quest_data.gd")
const QuestDialogueBuilderScript = preload("res://entities/npc/quest_dialogue_builder.gd")
const InteractPromptHelperScript = preload("res://ui/interact_prompt_helper.gd")

@export var npc_id: StringName = &""
@export var npc_name: String = "Villager"
@export var prompt_text: String = ""
@export var sprite_texture: Texture2D:
	set(value):
		sprite_texture = value
		_apply_sprite_visuals()
@export var sprite_tint: Color = Color.WHITE:
	set(value):
		sprite_tint = value
		_apply_sprite_visuals()
@export var sprite_hframes: int = 1:
	set(value):
		sprite_hframes = maxi(1, value)
		_apply_sprite_visuals()
@export var sprite_vframes: int = 1:
	set(value):
		sprite_vframes = maxi(1, value)
		_apply_sprite_visuals()
@export var sprite_scale: Vector2 = Vector2.ONE:
	set(value):
		sprite_scale = value
		_apply_sprite_visuals()
@export var sprite_offset: Vector2 = Vector2.ZERO:
	set(value):
		sprite_offset = value
		_apply_sprite_visuals()
@export var head_ui_offset_y: float = 0.0:
	set(value):
		head_ui_offset_y = value
		_apply_sprite_visuals()
@export var idle_fps: float = 0.0
@export var intro_dialogue: DialogueDataScript
@export var repeat_dialogue: DialogueDataScript
@export var dialogue_portrait: Texture2D
@export var completed_flag: StringName = &""
@export var cinematic_intro: NPCIntroDataScript
@export var talk_bgm_id_override: StringName = &""
@export var talk_sfx_id_override: StringName = &""

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_panel: PanelContainer = $PromptPivot/PromptPanel
@onready var prompt_label: Label = $PromptPivot/PromptPanel/PromptLabel
@onready var interaction_area: Area2D = $InteractionArea
@onready var quest_marker: Node2D = get_node_or_null("QuestMarker") as Node2D

const BASE_SPRITE_POS := Vector2(0, -15)

var _player_in_range: bool = false
var _prompt_base_y: float = 0.0
var _bob_time: float = 0.0
var _idle_anim_time: float = 0.0
var _pending_quest: QuestDataScript = null
var _pending_quest_state: int = -1
var _is_talking_to_me: bool = false


func _ready() -> void:
	_apply_sprite_visuals()
	if Engine.is_editor_hint():
		return
	add_to_group(&"npcs")

	if is_instance_valid(prompt_label):
		prompt_label.text = prompt_text if not prompt_text.is_empty() else InteractPromptHelperScript.get_prompt_text()
	if is_instance_valid(prompt_panel):
		_prompt_base_y = prompt_panel.position.y
		prompt_panel.visible = false

	if is_instance_valid(interaction_area):
		interaction_area.collision_layer = 0
		interaction_area.collision_mask = 2
		interaction_area.body_entered.connect(_on_body_entered)
		interaction_area.body_exited.connect(_on_body_exited)

	if is_instance_valid(quest_marker) and quest_marker.has_method("set_npc_id"):
		quest_marker.set_npc_id(npc_id)


func _apply_sprite_visuals() -> void:
	if not is_node_ready():
		return
	var spr: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	if not is_instance_valid(spr):
		return
	if sprite_texture != null:
		spr.texture = sprite_texture
	spr.hframes = maxi(1, sprite_hframes)
	spr.vframes = maxi(1, sprite_vframes)
	spr.frame = 0
	spr.scale = sprite_scale
	spr.position = BASE_SPRITE_POS + sprite_offset
	spr.modulate = sprite_tint

	var anchor_y: float = -34.0 + head_ui_offset_y
	if spr.texture != null:
		var frame_h: float = float(spr.texture.get_height()) / float(maxi(1, spr.vframes))
		var top_y: float = spr.position.y + (spr.offset.y * spr.scale.y) - (frame_h * 0.5 * spr.scale.y)
		anchor_y = top_y - 8.0 + head_ui_offset_y
	var prompt_pivot := get_node_or_null("PromptPivot") as Node2D
	if is_instance_valid(prompt_pivot):
		prompt_pivot.position.y = anchor_y
	var qm_node := get_node_or_null("QuestMarker") as Node2D
	if is_instance_valid(qm_node):
		qm_node.position.y = anchor_y


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if is_instance_valid(sprite) and idle_fps > 0.0 and sprite.hframes * sprite.vframes > 1:
		var total_frames: int = sprite.hframes * sprite.vframes
		_idle_anim_time += delta * idle_fps
		sprite.frame = int(floor(_idle_anim_time)) % total_frames

	if not is_instance_valid(prompt_panel):
		return
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	var intro_overlay: NPCIntroOverlayScript = _get_intro_overlay()
	var ui_open: bool = (is_instance_valid(dialogue_ui) and dialogue_ui.is_open()) or (is_instance_valid(intro_overlay) and intro_overlay.is_open())
	var should_show: bool = _player_in_range and not ui_open
	if is_instance_valid(prompt_panel):
		prompt_panel.visible = false
	if is_instance_valid(quest_marker) and quest_marker.has_method("set_suppressed"):
		quest_marker.set_suppressed(should_show)
	if should_show:
		_bob_time += delta * 4.5
	var bob_y: float = sin(_bob_time) * 1.5 if should_show else 0.0
	var prompt_y: float = minf(_prompt_base_y, -34.0) + bob_y
	var p_text: String = prompt_text if not prompt_text.is_empty() else InteractPromptHelperScript.get_prompt_text()
	InteractPromptHelperScript.update_hd_prompt(self, Vector2(0.0, prompt_y), p_text, should_show)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not _player_in_range:
		return
	if not event.is_action_pressed(&"interact"):
		return
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	var intro_overlay: NPCIntroOverlayScript = _get_intro_overlay()
	if not is_instance_valid(dialogue_ui) or dialogue_ui.is_open():
		return
	if is_instance_valid(intro_overlay) and intro_overlay.is_open():
		return

	var qm := _get_quest_manager()
	if is_instance_valid(qm) and npc_id != &"":
		qm.report_npc_talked(npc_id)

	var chosen_dialogue: DialogueDataScript = _pick_dialogue()
	if chosen_dialogue == null:
		return

	_connect_dialogue_signals(dialogue_ui)
	_is_talking_to_me = true
	_sync_quest_card_on_ui(dialogue_ui, qm)

	get_viewport().set_input_as_handled()
	if _should_play_cinematic_intro(intro_overlay):
		var npc_talk_bgm: StringName = talk_bgm_id_override if talk_bgm_id_override != &"" else chosen_dialogue.bgm_id
		var npc_talk_sfx: StringName = talk_sfx_id_override if talk_sfx_id_override != &"" else chosen_dialogue.talk_sfx_id
		var fallback_tex: Texture2D = sprite.texture if is_instance_valid(sprite) else sprite_texture
		var dialogue_id: int = dialogue_ui.get_instance_id()
		var sfx_ov: StringName = talk_sfx_id_override
		var bgm_ov: StringName = talk_bgm_id_override
		intro_overlay.start_intro(
			cinematic_intro,
			fallback_tex,
			npc_talk_bgm,
			npc_talk_sfx,
			func(prev_music: StringName) -> void:
				var ui_inst: Object = instance_from_id(dialogue_id)
				if is_instance_valid(ui_inst):
					(ui_inst as DialogueUIScript).start_dialogue(chosen_dialogue, sfx_ov, bgm_ov, prev_music)
		)
		return

	dialogue_ui.start_dialogue(chosen_dialogue, talk_sfx_id_override, talk_bgm_id_override)


func _should_play_cinematic_intro(intro_overlay: NPCIntroOverlayScript) -> bool:
	if not is_instance_valid(intro_overlay) or cinematic_intro == null or not cinematic_intro.enabled:
		return false
	if cinematic_intro.seen_flag != &"" and StoryFlags.has_flag(cinematic_intro.seen_flag):
		return false
	return true


func _get_intro_overlay() -> NPCIntroOverlayScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"npc_intro_overlay") as NPCIntroOverlayScript


func _pick_dialogue() -> DialogueDataScript:
	_pending_quest = null
	_pending_quest_state = -1

	var intro_pending: bool = completed_flag != &"" and not StoryFlags.has_flag(completed_flag)
	if not intro_pending and npc_id != &"":
		var qm := _get_quest_manager()
		if is_instance_valid(qm):
			var grouped: Dictionary = qm.get_npc_quests_by_state(npc_id)
			var ready_list: Array = grouped.get("ready", [])
			var available_list: Array = grouped.get("available", [])
			var active_list: Array = grouped.get("active", [])
			var total_quests: int = ready_list.size() + available_list.size() + active_list.size()
			if total_quests >= 2:
				var has_chat: bool = (repeat_dialogue != null or intro_dialogue != null)
				return _normalize_dialogue_portrait(
					QuestDialogueBuilderScript.build_hub_dialogue(
						npc_name, _resolve_dialogue_portrait(), grouped, has_chat, _has_met_npc()
					)
				)
			elif total_quests == 1:
				var quest: QuestDataScript = null
				var q_state: int = -1
				if not ready_list.is_empty():
					quest = ready_list[0] as QuestDataScript
					q_state = 2
				elif not available_list.is_empty():
					quest = available_list[0] as QuestDataScript
					q_state = 0
				elif not active_list.is_empty():
					quest = active_list[0] as QuestDataScript
					q_state = 1
				if quest != null:
					_pending_quest = quest
					_pending_quest_state = q_state
					return _normalize_dialogue_portrait(_build_quest_dialogue(quest, q_state))

	if completed_flag != &"" and StoryFlags.has_flag(completed_flag) and repeat_dialogue != null:
		return _normalize_dialogue_portrait(repeat_dialogue)
	var fallback_dlg: DialogueDataScript = intro_dialogue if intro_dialogue != null else repeat_dialogue
	return _normalize_dialogue_portrait(fallback_dlg)


func _build_quest_dialogue(quest: QuestDataScript, q_state: int, from_hub: bool = false) -> DialogueDataScript:
	var qm := _get_quest_manager()
	return QuestDialogueBuilderScript.build_quest_dialogue(
		quest, q_state, npc_name, _resolve_dialogue_portrait(), qm, _has_met_npc(), from_hub
	)


func _has_met_npc() -> bool:
	if completed_flag != &"" and StoryFlags.has_flag(completed_flag):
		return true
	if npc_id != &"" and StoryFlags.has_flag(StringName("met_npc_" + String(npc_id))):
		return true
	return false


func _sync_quest_card_on_ui(dialogue_ui: DialogueUIScript, qm: Node) -> void:
	if not is_instance_valid(dialogue_ui):
		return
	if _pending_quest != null and dialogue_ui.has_method("set_quest_card"):
		var card_info: Dictionary = QuestDialogueBuilderScript.build_quest_card_info(
			_pending_quest, _pending_quest_state, qm
		)
		dialogue_ui.set_quest_card(card_info)
	elif dialogue_ui.has_method("clear_quest_card"):
		dialogue_ui.clear_quest_card()


func _resolve_dialogue_portrait() -> Texture2D:
	if dialogue_portrait != null:
		return dialogue_portrait
	if intro_dialogue != null and intro_dialogue.portrait != null:
		return intro_dialogue.portrait
	if repeat_dialogue != null and repeat_dialogue.portrait != null:
		return repeat_dialogue.portrait
	return null


func _normalize_dialogue_portrait(dlg: DialogueDataScript) -> DialogueDataScript:
	if dlg == null or dlg.portrait != null:
		return dlg
	var resolved: Texture2D = _resolve_dialogue_portrait()
	if resolved == null:
		return dlg
	var cloned: DialogueDataScript = dlg.duplicate(false) as DialogueDataScript
	if cloned == null:
		return dlg
	cloned.portrait = resolved
	return cloned


func _make_simple_dialogue(text_body: String) -> DialogueDataScript:
	var dlg := DialogueDataScript.new()
	dlg.speaker_name = npc_name
	dlg.portrait = _resolve_dialogue_portrait()
	dlg.start_node_id = &"start"
	var node := DialogueNodeScript.new()
	node.node_id = &"start"
	node.text = text_body
	dlg.nodes = [node]
	return dlg


func _inject_accept_decline_choices(base_dlg: DialogueDataScript) -> DialogueDataScript:
	if base_dlg == null or base_dlg.nodes.is_empty():
		return base_dlg
	var cloned: DialogueDataScript = base_dlg.duplicate(true) as DialogueDataScript
	if cloned == null:
		return base_dlg
	# Find terminal node (no next_node_id and no choices) to attach Accept/Decline.
	var target_node: DialogueNodeScript = null
	for n in cloned.nodes:
		if n != null and n.next_node_id == &"" and n.choices.is_empty():
			target_node = n
			break
	if target_node == null:
		target_node = cloned.nodes[cloned.nodes.size() - 1]
	if target_node != null and target_node.choices.is_empty():
		var accept := DialogueChoiceScript.new()
		accept.label = "Accept Quest"
		accept.action_id = &"quest_accept"
		var decline := DialogueChoiceScript.new()
		decline.label = "Decline"
		decline.action_id = &"quest_decline"
		target_node.choices = [accept, decline]
	return cloned


func _connect_dialogue_signals(dialogue_ui: DialogueUIScript) -> void:
	if not is_instance_valid(dialogue_ui):
		return
	if not dialogue_ui.choice_selected.is_connected(_on_dialogue_choice_selected):
		dialogue_ui.choice_selected.connect(_on_dialogue_choice_selected)
	if not dialogue_ui.dialogue_finished.is_connected(_on_dialogue_finished):
		dialogue_ui.dialogue_finished.connect(_on_dialogue_finished)


func _on_dialogue_choice_selected(action_id: StringName) -> void:
	if not _is_talking_to_me:
		return
	var qm := _get_quest_manager()
	var dialogue_ui: DialogueUIScript = _get_dialogue_ui()
	var action_str: String = String(action_id)

	if action_str.begins_with("quest_select:"):
		if not is_instance_valid(qm) or not is_instance_valid(dialogue_ui):
			return
		var qid := StringName(action_str.substr("quest_select:".length()))
		var selected_q: QuestDataScript = qm.get_quest(qid) as QuestDataScript
		if selected_q == null:
			return
		_pending_quest = selected_q
		_pending_quest_state = int(qm.get_quest_state(qid))
		_sync_quest_card_on_ui(dialogue_ui, qm)
		var q_dlg: DialogueDataScript = _normalize_dialogue_portrait(
			_build_quest_dialogue(selected_q, _pending_quest_state, true)
		)
		dialogue_ui.transition_dialogue(q_dlg)
		return

	if action_id == &"npc_chat":
		_pending_quest = null
		_pending_quest_state = -1
		if is_instance_valid(dialogue_ui):
			_sync_quest_card_on_ui(dialogue_ui, qm)
			var chat_dlg: DialogueDataScript = repeat_dialogue if repeat_dialogue != null else intro_dialogue
			if chat_dlg != null:
				dialogue_ui.transition_dialogue(_normalize_dialogue_portrait(chat_dlg))
		return

	if action_id == &"npc_leave" or action_id == &"quest_later":
		_pending_quest = null
		_pending_quest_state = -1
		return

	if _pending_quest == null or not is_instance_valid(qm):
		return
	if action_id == &"quest_accept":
		qm.start_quest(_pending_quest.quest_id)
		_pending_quest = null
		_pending_quest_state = -1
	elif action_id == &"quest_decline":
		qm.decline_quest(_pending_quest.quest_id)
		_pending_quest = null
		_pending_quest_state = -1
	elif action_id == &"quest_turn_in":
		qm.turn_in_quest(_pending_quest.quest_id)
		_pending_quest = null
		_pending_quest_state = -1


func _on_dialogue_finished(_dialogue: DialogueDataScript) -> void:
	if not _is_talking_to_me:
		return
	_is_talking_to_me = false
	if npc_id != &"":
		StoryFlags.set_flag(StringName("met_npc_" + String(npc_id)), true)
	if _pending_quest == null:
		return
	var quest := _pending_quest
	var q_state := _pending_quest_state
	_pending_quest = null
	_pending_quest_state = -1
	var qm := _get_quest_manager()
	if not is_instance_valid(qm):
		return
	if q_state == 0 and quest.auto_accept:
		qm.start_quest(quest.quest_id)
	elif q_state == 2:
		qm.turn_in_quest(quest.quest_id)


func _get_quest_manager() -> Node:
	return get_node_or_null("/root/QuestManager")


func _get_dialogue_ui() -> DialogueUIScript:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"dialogue_ui") as DialogueUIScript


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerScript and not (body as PlayerScript).is_dead():
		_player_in_range = true
		_bob_time = 0.0


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerScript:
		_player_in_range = false
