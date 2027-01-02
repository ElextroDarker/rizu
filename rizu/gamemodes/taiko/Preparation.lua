local Objects = require("chart.format.osu.Objects")
local Timings = require("sea.chart.Timings")
local TimingValuesFactory = require("sea.chart.TimingValuesFactory")

local Preparation = {}

-- Fill the Chartdiff fields required by Chartdiff.struct validation and by
-- ChartsRepo:getChartdiffByChartdiffKey. Difficulty calc for taiko is not
-- implemented yet; ratings are zero and density/sv data are 128 zeroes.
---@param chart chart.Chart
---@param base rizu.gamemodes.taiko.ReplayBase
---@param meta sea.Chartmeta
---@return sea.Chartdiff
function Preparation.compute(chart, base, meta)
        -- Force osu!taiko accuracy display: taiko charts are always osu!,
        -- so use the osuod timings system (percent accuracy, osu! grades),
        -- ignoring the user's accuracy setting.
        local od = chart.data.overall_difficulty or 5
        base.timings = Timings("osuod", od)
        base.timing_values = TimingValuesFactory:get(base.timings)
        assert(base.rate >= 0.25 and base.rate <= 4, "Taiko prototype: supported rates are 0.25x–4x.")
        local ctx = require("sea.compute.ComputeContext")()
        ctx.chart = chart
        ctx:swapVelocityType()
        ---@type chart.osu.TaikoObject[]
        local objects = Objects.get(chart, "taiko")
        ---@type number
        local ending = objects[1].time
        for _, object in ipairs(objects) do
                if object.end_time > ending then ending = object.end_time end
        end

        -- Count notes and judges (a big note / balloon / roll counts as its
        -- target number of hits).
        local notes_count = 0
        local judges_count = 0
        local note_types_count = {}
        for _, object in ipairs(objects) do
                notes_count = notes_count + 1
                if object.kind == "note" then
                        local n = object.big and 2 or 1
                        judges_count = judges_count + n
                        note_types_count["tap"] = (note_types_count["tap"] or 0) + 1
                elseif object.kind == "spinner" then
                        judges_count = judges_count + (object.target or 1)
                        note_types_count["laser"] = (note_types_count["laser"] or 0) + 1
                else
                        -- roll
                        judges_count = judges_count + (object.target or 1)
                        note_types_count["hold"] = (note_types_count["hold"] or 0) + 1
                end
        end
        local density_data, sv_data = {}, {}
        for i = 1, 128 do density_data[i] = 0; sv_data[i] = 0 end

        -- chartdiff_key fields (hash/index from meta, modifiers empty, rate+mode)
        return {
                hash = meta.hash,
                index = meta.index,
                modifiers = {},
                rate = base.rate,
                mode = "taiko",
                -- computed fields
                inputmode = "1taiko",
                start_time = objects[1].time,
                duration = ending - objects[1].time,
                notes_count = notes_count,
                judges_count = judges_count,
                note_types_count = note_types_count,
                density_data = density_data,
                sv_data = sv_data,
                enps_diff = 0,
                osu_diff = 0,
                rizu_diff = 0,
                notes_preview = "",
        }
end

return Preparation
