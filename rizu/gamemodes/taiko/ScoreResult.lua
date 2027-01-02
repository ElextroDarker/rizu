local ScoreResult = require("rizu.gameplay.ScoreResult")
local Timings = require("sea.chart.Timings")

---@class rizu.gamemodes.taiko.ScoreResult : rizu.gameplay.ScoreResult
---@operator call: rizu.gamemodes.taiko.ScoreResult
local TaikoResult = ScoreResult + {}

---@param engine rizu.gamemodes.taiko.Engine
function TaikoResult:new(engine)
        ScoreResult.new(self, engine)
        if not self.mode then self.mode = "taiko" end
        self.rules = engine.rules
        local od = 5
        if engine.chart and engine.chart.data then
                od = engine.chart.data.overall_difficulty or od
        end
        self.taiko_timings = Timings("osuod", od)
end

---@return number
function TaikoResult:getAccuracy()
        local rules = self.rules
        local a = rules and rules.accuracy or 0
        return a, ("%05.2f%%"):format(a * 100)
end

---@return integer[]
function TaikoResult:getJudgeCounts()
        local rules = self.rules
        if not rules then return {0, 0, 0} end
        return {rules.greats or 0, rules.goods or 0, rules.misses or 0}
end

---@return integer
---@return integer
function TaikoResult:getMaxCombo()
        local rules = self.rules
        if not rules then return 0, 0 end
        return rules.max_combo or rules.combo or 0, rules.note_count or 0
end

---@return boolean
function TaikoResult:isPassed()
        local rules = self.rules
        return rules and rules:isPassed() or false
end

---@return string?
function TaikoResult:getNormalscoreText()
        local rules = self.rules
        return rules and tostring(rules.score) or "0"
end

---@return {left: integer, center: integer, right: integer, scratch: integer}
function TaikoResult:getMissCounts()
        return {left = 0, center = 0, right = 0, scratch = 0}
end

---@return rizu.ScoreSystem?
function TaikoResult:getJudging()
        return {
                timings = self.taiko_timings,
                subtimings = nil,
                getJudgeNames = function() return {"great", "good", "miss"} end,
        }
end

return TaikoResult
