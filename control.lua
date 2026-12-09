local function ensure_storage_integrity()
	if not storage then
		return
	end
	storage.diesel_filters = storage.diesel_filters or {}
	storage.reg_to_unit = storage.reg_to_unit or {}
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

script.on_init(ensure_storage_integrity)
script.on_configuration_changed(function(data)
	ensure_storage_integrity()
	migrate_existing_entities()
end)

script.on_event(defines.events.on_script_trigger_effect, function(event)
	if event.effect_id ~= "diesel-machine-placed" then
		return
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
