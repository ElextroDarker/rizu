local Gamemode = require("rizu.gameplay.Gamemode")
local Input = require("rizu.gamemodes.taiko.Input")
local Preparation = require("rizu.gamemodes.taiko.Preparation")
local ReplayBase = require("rizu.gamemodes.taiko.ReplayBase")

---@class rizu.gamemodes.taiko.Gamemode : rizu.gameplay.Gamemode
local TaikoGamemode = Gamemode + {}

TaikoGamemode.name = "taiko"
TaikoGamemode.ReplayBase = ReplayBase
TaikoGamemode.bindings = Input.bindings
TaikoGamemode.renderer = "rizu.gamemodes.taiko.osu.OsuTaikoRenderer"
TaikoGamemode.osu_skin_key = "osu/1taiko"

---@param chart chart.Chart
---@param base rizu.gamemodes.taiko.ReplayBase
function TaikoGamemode:prepare(chart, base, meta, config)
        return Preparation.compute(chart, base, meta)
end

---@param input_config table?
---@param input_mode string?
---@return rizu.gamemodes.taiko.Input
function TaikoGamemode:createInput(input_config, input_mode)
        return Input(input_config, input_mode)
end

---@return rizu.gamemodes.taiko.Engine
function TaikoGamemode:createEngine()
        return require("rizu.gamemodes.taiko.Engine")()
end

return TaikoGamemode
