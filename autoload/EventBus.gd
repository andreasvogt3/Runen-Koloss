extends Node

## Globaler EventBus zur Entkopplung von Spieler, Bauteilen, Synergien, Gegnern und UI.

# Geforderte Kernsignale
signal part_attached(part: Node3D, data: Resource, socket_index: int)
signal part_detached(part: Node3D, data: Resource, socket_index: int)
signal shrapnel_fired(origin: Vector3, part_count: int)
signal core_damaged(current_hp: float, max_hp: float, amount: float)
signal enemy_killed(enemy: Node3D, data: Resource, world_pos: Vector3)
signal wave_started(wave_number: int, wave_title: String, total_enemies: int)
signal wave_completed(wave_number: int)
signal synergy_activated(synergy_id: String, display_name: String, description: String)

# Zusaetzliche entkoppelte Gameplay-, VFX- und UI-Signale
signal synergy_deactivated(synergy_id: String)
signal synergies_updated(active_synergies: Array[Dictionary], stone_count: int, burning_wood_count: int, trebuchet_count: int, spear_count: int)
signal core_stats_changed(current_hp: float, max_hp: float, total_mass: float, speed_ratio: float, attached_count: int, max_sockets: int, shrapnel_cd_ratio: float)
signal temp_armor_changed(current_armor: float)
signal enemy_count_changed(remaining: int)
signal xp_gained(amount: int, total_shards: int)
signal upgrade_selected(upgrade: Resource)
signal game_over(wave_reached: int, enemies_killed: int, total_shards: int)
signal request_hit_stop(duration: float)
signal request_screen_shake(intensity: float, duration: float)
signal spawn_projectile(config: Dictionary)
signal spawn_fire_zone(world_pos: Vector3, radius: float, duration: float, dps: float)
signal spawn_loose_part(part_data: Resource, world_pos: Vector3, launch_velocity: Vector3)
signal spawn_rune_shard(world_pos: Vector3, value: int)
signal earthquake_triggered(origin: Vector3, radius: float, damage: float)
signal camp_destroyed(world_pos: Vector3)
signal part_burn_state_changed(part: Node3D, is_burning: bool)
signal spawn_damage_number(world_pos: Vector3, amount: float, color: Color, is_crit: bool)
signal boss_wave_triggered(boss_data_path: String)
signal boss_spawned(boss_name: String, boss_title: String, max_hp: float, phase_count: int)
signal boss_hp_changed(current_hp: float, max_hp: float, phase: int, phase_count: int)
signal boss_defeated(boss_name: String)
signal mission_completed(mission_id: int, mission_title: String, reward_text: String)

# Overhaul: POIs, Schwung, Verwuestungs-Combo & Welt-Events
signal poi_registered(poi_id: int, poi_type: int, title: String, world_pos: Vector3)
signal poi_updated(poi_id: int, world_pos: Vector3, active: bool)
signal poi_completed(poi_id: int, poi_type: int, title: String, reward_text: String)
signal combo_updated(combo_count: int, multiplier: float, timer_ratio: float)
signal momentum_updated(momentum_ratio: float, is_overdrive: bool)
signal world_event_toast(title: String, subtitle: String, accent_color: Color)
signal stronghold_progress_changed(destroyed: int, total: int)

# 7-Feature Ausbau: Audio-Dynamik, Evolution, Speed-Boost, Ueberladung & Q/E/R-Faehigkeiten
signal speed_boost_changed(stamina_ratio: float, is_boosting: bool, is_exhausted: bool)
signal overload_changed(overload_level: int, overload_ratio: float, attached_count: int)
signal core_evolution_changed(stage: int, dominant_theme: String, aura_color: Color)
signal active_abilities_updated(slots: Array[Dictionary])
signal ability_triggered(slot_key: String, ability_id: String, display_name: String)
signal core_motion_audio(speed_ratio: float, total_mass: float, is_boosting: bool)
signal heavy_impact_audio(impact_strength: float, total_mass: float, surface_type: String)
