local function ensure_storage_integrity()
	if not storage then
		return
	end
	storage.diesel_filters = storage.diesel_filters or {}
	storage.reg_to_unit = storage.reg_to_unit or {}
	storage.diesel_machines_diesel_collectors = storage.diesel_machines_diesel_collectors or {}
end

local function migrate_existing_entities()
	ensure_storage_integrity()
	for unit_num, data in pairs(storage.diesel_filters) do
		if type(data) == "table" and data.engine then
			local engine = data.engine
			local filter = data.filter

			if engine and engine.valid then
				local reg_id = script.register_on_object_destroyed(engine)
				storage.reg_to_unit[reg_id] = unit_num
				storage.diesel_filters[unit_num] = filter
			else
				if filter and filter.valid then
					filter.destroy()
				end
				storage.diesel_filters[unit_num] = nil
			end
		end
	end
end

local function register_collector(collector)
	if not (collector and collector.valid and collector.name == "diesel-asteroid-collector") then
		return
	end
	if not storage.diesel_machines_diesel_collectors[collector.unit_number] then
		storage.diesel_machines_diesel_collectors[collector.unit_number] = {
			collector = collector,
			engine = collector.surface.find_entity("diesel-asteroid-collector-hidden-engine", collector.position),
		}
	end
end

local function on_configuration_changed()
	ensure_storage_integrity()
	migrate_existing_entities()
	if not prototypes.entity["diesel-asteroid-collector"] then
		return
	end
	for _, surface in pairs(game.surfaces) do
		for _, collector in
			pairs(surface.find_entities_filtered({
				name = "diesel-asteroid-collector",
			}))
		do
			register_collector(collector)
		end
	end
end

script.on_init(ensure_storage_integrity)
script.on_configuration_changed(on_configuration_changed)

script.on_event(defines.events.on_script_trigger_effect, function(event)
	ensure_storage_integrity()
	if event.effect_id == "diesel-collector-built" then
		register_collector(event.source_entity or event.target_entity)
	end
end)

script.on_nth_tick(60, function()
	ensure_storage_integrity()
	for id, data in pairs(storage.diesel_machines_diesel_collectors) do
		local collector = data.collector
		if not (collector and collector.valid) then
			if data.engine and data.engine.valid then
				data.engine.destroy()
			end
			storage.diesel_machines_diesel_collectors[id] = nil
		else
			if not (data.engine and data.engine.valid) then
				data.engine = collector.surface.create_entity({
					name = "diesel-asteroid-collector-hidden-engine",
					position = collector.position,
					direction = collector.direction,
					force = collector.force,
					create_build_effect_smoke = false,
					move_stuck_players = true,
				})
				if data.engine then
					data.engine.destructible = false
					data.engine.operable = false
					local recipe = "diesel-asteroid-collector-working"
					if data.engine.set_recipe and data.engine.force.recipes[recipe] then
						data.engine.set_recipe(recipe)
						data.engine.recipe_locked = true
						data.engine.disabled_by_script = false
					end
				end
			end

			if data.engine and data.engine.valid then
				local has_fuel = false
				if data.engine.get_fluid_contents then
					for _, amount in pairs(data.engine.get_fluid_contents()) do
						if amount > 0 then
							has_fuel = true
							break
						end
					end
				end
				local working = (data.engine.is_crafting() or data.engine.energy > 0) and has_fuel
				if collector.active ~= working then
					collector.disabled_by_script = not working
				end
			end
		end
	end
end)

script.on_event(defines.events.on_object_destroyed, function(event)
	ensure_storage_integrity()
	local unit_num = storage.reg_to_unit[event.registration_number]
	if unit_num then
		local filter = storage.diesel_filters[unit_num]
		if filter and filter.valid then
			filter.destroy()
		end
		storage.diesel_filters[unit_num] = nil
		storage.reg_to_unit[event.registration_number] = nil
	end
end)

script.on_event(defines.events.on_player_rotated_entity, function(event)
	ensure_storage_integrity()
	local engine = event.entity
	if not (engine and engine.valid) then
		return
	end

	local filter = storage.diesel_filters[engine.unit_number]
	if filter and filter.valid then
		filter.direction = engine.direction
	end
end)

script.on_event({
	defines.events.on_entity_died,
	defines.events.on_player_mined_entity,
	defines.events.on_robot_mined_entity,
	defines.events.script_raised_destroy,
}, function(event)
	ensure_storage_integrity()
	local collector = event.entity
	if not (collector and collector.valid and collector.name == "diesel-asteroid-collector") then
		return
	end
	local data = storage.diesel_machines_diesel_collectors[collector.unit_number]
	if data then
		if data.engine and data.engine.valid then
			data.engine.destroy()
		end
		storage.diesel_machines_diesel_collectors[collector.unit_number] = nil
	end
end)
