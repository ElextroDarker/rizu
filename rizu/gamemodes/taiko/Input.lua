local class = require("class")
local InputBinder = require("rizu.input.InputBinder")
local KeyPhysicInputEvent = require("rizu.input.KeyPhysicInputEvent")

---@class rizu.gamemodes.taiko.Input
---@operator call: rizu.gamemodes.taiko.Input
local Input = class()

-- Reference default layout (physical KDDK):
--   F = don-left, J = don-right, D = kat-left, K = kat-right.
-- Actual bindings live in the InputBinder config under inputmode "1taiko".
Input.bindings = {f = 1, j = 2, d = 3, k = 4}

---@param config table
---@param input_mode string?
function Input:new(config, input_mode)
	local mode = input_mode or "1taiko"
	local existing = config[mode]
	if not existing or next(existing) == nil then
		-- Seed DFJK defaults on first use so the game is playable out of the box.
		config[mode] = {
			[1] = {{"f", "keyboard", 0}},
			[2] = {{"j", "keyboard", 0}},
			[3] = {{"d", "keyboard", 0}},
			[4] = {{"k", "keyboard", 0}},
		}
	end
	self.binder = InputBinder(config, mode)
end

---@param event table
---@return rizu.VirtualInputEvent?
function Input:transform(event)
	local physic_event = KeyPhysicInputEvent.fromInputChangedEvent(event)
	return physic_event and self.binder:transform(physic_event)
end

return Input
