local class = require("class")
local thread = require("thread")
local Timings = require("sea.chart.Timings")
local Subtimings = require("sea.chart.Subtimings")
local TimingValuesFactory = require("sea.chart.TimingValuesFactory")
local TimingSystems = require("rizu.engine.scoring.TimingSystems")

--[[
How the last play of the selected chart went, or the score that `ui.api.scores:loadSelectedResult()`
replayed: accuracy, judges, every hit, and what the play was made with.
]]

---@class rizu.api.Chartdiff
---@field enps_diff number
---@field osu_diff number
---@field rizu_diff number?
---@field notes_count integer
---@field judges_count integer notes plus long note ends
---@field duration number seconds at rate 1
---@field rate number
---@field inputmode string e.g. "7key", after modifiers

---@class rizu.api.Result.Judging
---@field timings {name: string, data: number}? The same systems as `rizu.api.Play.TimingSystem`, with the value in `data`.
---@field subtimings {name: string, data: number}? osu!mania's score version: name "scorev", the version in `data`.
---@field getJudgeNames fun(self: rizu.api.Result.Judging): string[] From the best judge to the miss.

---@class rizu.api.Result.Hit
---@field time number Seconds from the start of the chart.
---@field kind "hit"|"miss"|"early" "early" is a press too far before the note to be a hit.
---@field delta number Seconds off the note, negative is early. 0 unless kind is "hit".
---@field judge integer? Index in getJudgeCounts().
---@field accuracy number Seconds. Normalscore accuracy of the play up to this note.
---@field mean number Seconds. Mean delta of the play up to this note.
---@field normalscore number 0..1, the normalscore of the play up to this note.

---@class rizu.api.Result
---@operator call: rizu.api.Result
---@field private game rizu.game.GameController
local Result = class()

---@param game rizu.game.GameController
function Result:new(game)
        self.game = game
end

---@param self rizu.api.Result
---@return sea.Chartplay? chartplay The replayed score, nil after a play.
local function getReplayedScore(self)
        local game = self.game ---@diagnostic disable-line: invisible
        return game.resultController.replay and game.computeContext.chartplay or nil
end

function Result:getChartdiff() return self.game.computeContext.chartdiff --[[@as rizu.api.Chartdiff?]] end

---@return number
function Result:getRate()
        local score = getReplayedScore(self)
        return score and score.rate or self.game.replayBaseConfigurator.rate
end

---@param self rizu.api.Result
---@return (sea.ReplayBase|rizu.gameplay.ReplayBaseConfigurator)?
local function getReplayBase(self)
        local game = self.game ---@diagnostic disable-line: invisible
        local result_controller = game.resultController
        return result_controller.replay and result_controller.replay_base or game.replayBaseConfigurator
end

---@return rizu.api.Mutator[]
function Result:getMutators()
        local replay_base = getReplayBase(self)
        return replay_base and replay_base.modifiers or {}
end

---@return rizu.gameplay.ScoreResult?
function Result:getResult()
        return self.game.gameplayInteractor.result
end

---@param self rizu.api.Result
---@return rizu.gamemodes.mania.ScoreResult
local function maniaResult(self)
        return assert(self:getResult()) --[[@as rizu.gamemodes.mania.ScoreResult]]
end

---@param self rizu.api.Result
---@return sea.Chartplay?
local function taikoChartplay(self)
        local cp = getReplayedScore(self)
        if cp and cp.judges and #cp.judges == 3 then return cp end
end

---@param self rizu.api.Result
---@return rizu.gamemodes.taiko.ScoreResult?
local function taikoLiveResult(self)
        local r = self:getResult()
        if r and r.mode == "taiko" and r.rules then return r --[[@as rizu.gamemodes.taiko.ScoreResult]] end
end

---Whether the result has full judging data.
---@return boolean
function Result:hasScore()
        if taikoChartplay(self) or taikoLiveResult(self) then return true end
        local result = self:getResult()
        if not result or result.mode ~= "mania" then return false end
        local score = maniaResult(self).score_engine
        return score.judgesSource ~= nil and score.accuracySource ~= nil
end

---@return rizu.api.Result.Judging
function Result:getJudging()
        local live = taikoLiveResult(self)
        if live then return live:getJudging() end
        if taikoChartplay(self) then
                local cd = self:getChartdiff()
                local od = (cd and cd.osu_diff and cd.osu_diff > 0) and cd.osu_diff or 5
                return {
                        timings = Timings("osuod", od),
                        subtimings = nil,
                        getJudgeNames = function() return {"great", "good", "miss"} end,
                }
        end
        return maniaResult(self).score_engine.judgesSource --[[@as rizu.api.Result.Judging]]
end

---@return number accuracy 0..1
---@return string text
function Result:getAccuracy()
        local live = taikoLiveResult(self)
        if live then return live:getAccuracy() end
        local cp = taikoChartplay(self)
        if cp then
                local a = cp.accuracy or 0
                return a, ("%05.2f%%"):format(a * 100)
        end
        local source = assert(maniaResult(self).score_engine.accuracySource)
        return source:getAccuracy(), source:getAccuracyString()
end

---@return boolean
function Result:isPassed()
        local live = taikoLiveResult(self)
        if live then return live:isPassed() end
        local cp = taikoChartplay(self)
        if cp then return cp.pass == true end
        return assert(maniaResult(self).score_engine.healthsSource):isPassed()
end

---@return number score
---@return string text
function Result:getScore()
        local live = taikoLiveResult(self)
        if live then
                local r = live.rules
                return r and (r.score or 0) or 0, tostring(r and r.score or 0)
        end
        local cp = taikoChartplay(self)
        if cp then return cp.score or 0, tostring(cp.score or 0) end
        local source = assert(maniaResult(self).score_engine.scoreSource)
        return source:getScore(), source:getScoreString()
end

---@return integer[]
function Result:getJudgeCounts()
        local live = taikoLiveResult(self)
        if live then return live:getJudgeCounts() end
        local cp = taikoChartplay(self)
        if cp then return cp.judges end
        return assert(maniaResult(self).score_engine.judgesSource):getJudges()
end

---@return integer max_combo
---@return integer possible
function Result:getMaxCombo()
        local live = taikoLiveResult(self)
        if live then return live:getMaxCombo() end
        local cp = taikoChartplay(self)
        if cp then
                local cd = self:getChartdiff()
                return cp.max_combo or 0, cd and cd.judges_count or 0
        end
        local source = maniaResult(self).score_engine.comboSource
        local possible = source and source:getMaxPossibleCombo()
        return source and source:getMaxCombo() or 0, possible or maniaResult(self).judges_count
end

---@return string? text
function Result:getNormalscoreText()
        local live = taikoLiveResult(self)
        if live then return live:getNormalscoreText() end
        local cp = taikoChartplay(self)
        if cp then
                local a = cp.accuracy or 0
                return ("%05.2f%%"):format(a * 100)
        end
        local normalscore = maniaResult(self).score_engine.scores.soundsphere
        return normalscore and normalscore:getAccuracyString()
end

---@class rizu.api.Result.MissCounts
---@field left integer
---@field center integer
---@field right integer
---@field scratch integer

---@return rizu.api.Result.MissCounts
function Result:getMissCounts()
        if taikoLiveResult(self) or taikoChartplay(self) then
                return {left = 0, center = 0, right = 0, scratch = 0}
        end
        local base = maniaResult(self).score_engine.scores.base
        return {
                left = base.leftMissCount,
                center = base.centerMissCount,
                right = base.rightMissCount,
                scratch = base.scratchMissCount,
        }
end

---@return integer
function Result:getPauseCount()
        local score = getReplayedScore(self)
        if score then return score.pause_count or 0 end
        local live = taikoLiveResult(self)
        if live then return live.pause_count or 0 end
        return maniaResult(self).pause_count
end

---@return number? early
---@return number? late
---@return string? err
function Result:getHitWindow()
        local judging = self:getJudging()
        if not judging.timings then
                return
        end
        local timing_values, err = TimingValuesFactory:get(judging.timings, judging.subtimings)
        if not timing_values then
                return nil, nil, err
        end
        local window = timing_values.ShortNote.hit
        return window[1], window[2]
end

---@return rizu.api.Result.Hit[]
function Result:getHits()
        if not self:hasScore() then return {} end
        if taikoLiveResult(self) or taikoChartplay(self) then return {} end
        local score_engine = maniaResult(self).score_engine
        local judges_source = score_engine.judgesSource
        local key = judges_source and judges_source:getKey()
        local hits = {} ---@type rizu.api.Result.Hit[]
        for i, slice in ipairs(score_engine.sequence) do
                local base, normalscore = slice.base, slice.soundsphere or {}
                local judges = slice[key] ---@type table?
                local is_hit = not base.isMiss and not base.isEarlyHit
                hits[i] = {
                        time = base.currentTime,
                        kind = base.isMiss and "miss" or base.isEarlyHit and "early" or "hit",
                        delta = is_hit and base.deltaTime or 0,
                        judge = judges and (judges.visual_judge or judges.last_judge),
                        accuracy = normalscore.accuracyAdjusted or 0,
                        mean = base.lastMean or 0,
                        normalscore = normalscore.score or 0,
                }
        end
        return hits
end

---@return string[]
function Result:getRescoreSystems() return TimingSystems.selectable end

---@return boolean? ok
---@return string? err
function Result:rescore(system, value, osu_score_version)
        if taikoLiveResult(self) or taikoChartplay(self) then
                return nil, "Taiko rescore is not implemented yet."
        end
        if not self:hasScore() then
                return nil, "There is no result to rescore."
        end
        local subtimings ---@type sea.Subtimings?
        if system == "osuod" then
                subtimings = Subtimings("scorev", osu_score_version or 1)
                value = value and math.floor(value * 10 + 0.5) / 10
        end
        return maniaResult(self).score_engine:rescore(Timings(system, value), subtimings)
end

---@param self rizu.api.Result
---@param mode "retry"|"replay"
---@param f fun(ok: boolean, err: string?)
local function loadGameplay(self, mode, f)
        local game = self.game ---@diagnostic disable-line: invisible
        if taikoLiveResult(self) or taikoChartplay(self) then
                return f(false, "Taiko replay is not implemented yet.")
        end
        thread.coro(function()
                local ok, result = pcall(game.resultController.replayNoteChartAsync, game.resultController,
                        mode, game.scoreSelector.chartplay)
                if not ok then
                        print("failed to load gameplay:", result)
                        return f(false, tostring(result))
                end
                f(result and true or false)
        end)()
end

---@param f fun(ok: boolean, err: string?)
function Result:retry(f) loadGameplay(self, "retry", f) end

---@param f fun(ok: boolean, err: string?)
function Result:watch(f) loadGameplay(self, "replay", f) end

function Result:close() self.game.resultController:unload() end

return Result
