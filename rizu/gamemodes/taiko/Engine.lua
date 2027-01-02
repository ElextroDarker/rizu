local RulesEngine = require("rizu.engine.RulesEngine")
local ScoreResult = require("rizu.gamemodes.taiko.ScoreResult")
local Rules = require("rizu.gamemodes.taiko.Rules")

---@class rizu.gamemodes.taiko.Engine : rizu.RulesEngine
---@operator call: rizu.gamemodes.taiko.Engine
---@field rules rizu.gamemodes.taiko.Rules
local TaikoEngine = RulesEngine + {}

TaikoEngine.mode = "taiko"

function TaikoEngine:createRules()
	self.sound_index = 0
	local rules = Rules(self.chart)
	self.healthsSource = rules
	return rules
end

function TaikoEngine:updateNotes()
	RulesEngine.updateNotes(self)
	local rules = self.rules
	for i = self.sound_index + 1, #rules.sounds do
		self:playSamples(rules.objects[rules.sounds[i]].sounds)
	end
	self.sound_index = #rules.sounds
end

---Minimal ScoreEngine-shaped shim so ScoreSaver:saveScore's
---`assert(rhythm_engine.score_engine)` passes and the local save path runs.
---@return table
function TaikoEngine:ensureScoreEngine()
        if self.score_engine then return self.score_engine end

        local rules = self.rules
        local notes = rules and (rules.note_count or 0) or 0
        local hits = rules and (rules.hits or 0) or 0
        local misses = rules and (rules.misses or 0) or 0
        local greats = rules and (rules.greats or 0) or 0
        local goods = rules and (rules.goods or 0) or 0
        local accuracy = rules and (rules.accuracy or 0) or 0
        local max_combo = rules and (rules.max_combo or rules.combo or 0) or 0
        local score = rules and (rules.score or 0) or 0
        local passed = rules and rules:isPassed() or false

        -- Build a minimal object shaped like a ScoreEngine, populated from Rules.
        -- The factory reads judgesSource, healthsSource, comboSource, scores.*,
        -- and calls addScoreSystem — we stub addScoreSystem to return a dummy
        -- object with :getAccuracy() so the factory doesn't crash.
        local stubbed = {
                getAccuracy = function() return accuracy end,
        }

        local score_engine = {
                chart_info = {
                        notes_count = notes,
                        judges_count = notes,
                        inputmode = "1taiko",
                },
                events = rules and rules.events or {},
                judgesSource = {
                        getJudges = function() return {greats, goods, misses} end,
                        getNotPerfect = function() return goods + misses end,
                },
                healthsSource = {
                        isPassed = function() return passed end,
                },
                comboSource = {
                        getMaxCombo = function() return max_combo end,
                },
                scores = {
                        base = {
                                hitCount = hits,
                                notes_count = notes,
                                missCount = misses,
                                accuracy = accuracy,
                                score = score,
                        },
                        soundsphere = {
                                getScore = function() return accuracy end,
                                accuracyAdjusted = accuracy,
                        },
                },
                addScoreSystem = function() return stubbed end,
        }
        self.score_engine = score_engine
        return score_engine
end

---@return rizu.gamemodes.taiko.ScoreResult
---@return boolean
function TaikoEngine:hasResult()
        -- A taiko play has a result once the rules engine has seen any event
        -- (or we've built one via ensureScoreEngine). The base RhythmEngine
        -- checks score_engine/result which taiko fills lazily.
        if self.result then return true end
        if self.rules and self.rules.events and #self.rules.events > 0 then return true end
        return false
end

function TaikoEngine:getResult()
        self:ensureScoreEngine()
        return ScoreResult(self)
end

return TaikoEngine
