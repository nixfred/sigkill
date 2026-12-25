#pragma once
#include "Session.h"

namespace sk
{
// Wall time between gameplay ticks, independent of the simulation step and any time dilation.
struct FrameTimes
{
    std::vector<double> samples;
    int count() const { return int(samples.size()); }
    void add(double seconds)
    {
        if (seconds > 0 && std::isfinite(seconds))
            samples.push_back(seconds);
    }
    double meanFps() const
    {
        double total = 0;
        for (double seconds : samples)
            total += seconds;
        return total > 0 ? count() / total : 0;
    }
    double worstMs() const
    {
        return samples.empty() ? 0 : 1000 * *std::max_element(samples.begin(), samples.end());
    }
    double p95Ms() const
    {
        if (samples.empty())
            return 0;
        auto sorted = samples;
        const auto index = sorted.size() - 1 - sorted.size() / 20;
        std::nth_element(sorted.begin(), sorted.begin() + index, sorted.end());
        return 1000 * sorted[index];
    }
    int stalls() const
    {
        return int(std::count_if(samples.begin(), samples.end(), [](double t) { return t > .1; }));
    }
};

// The bot reads the world like a HUD. Only controller inputs cross back into the game.
inline Input playthroughInput(const Session& s)
{
    const auto& g = s.goal();
    Input in;
    V travel;
    V aim;
    if (g.kind == "reach" || g.kind == "log" || !g.prop.empty())
        travel = (s.destination() - s.player).flat().unit();
    double best = 1e6;
    const Foe* focus = nullptr;
    bool ping = false;
    for (auto& e : s.enemies)
    {
        V d = e.pos - s.eye();
        if (e.asleep && s.relevant(e) && d.len() < 17)
            ping = true;
        if (e.asleep || e.kind() == "black" || (e.kind() == "parent" && g.id != "parent"))
            continue;
        if (e.kind() == "shell" && g.id != "term" && (s.rail != 3 || s.step < 3))
            continue;
        if (s.trace(s.eye(), d.unit(), d.len()) < d.len())
            continue;
        double score = d.len();
        if (e.kind() == "shell")
            score = -100;
        if (e.kind() == "wall")
            score += 10;
        if (score < best)
        {
            best = score;
            focus = &e;
        }
    }
    if (focus)
    {
        aim = focus->pos - s.eye();
        in.slot = focus->kind() == "shell" ? (g.id == "term" ? 1 : 2) : 0;
        if (focus->kind() == "hunter" && focus->adapted == 0 && s.guns[1].ammo > 0)
            in.slot = 1;
        if (focus->kind() == "node" && s.rail == 3)
            in.slot = 2;
        in.fire = true;
        if (focus->kind() == "wall" && aim.len() < 4.5 && s.programs[0])
            in.breaker = true;
        if (g.kind == "kill" && aim.len() > 8)
            travel = aim.flat().unit();
    }
    else if (g.kind == "kill" && s.enemies.size())
        travel = (s.destination() - s.player).flat().unit();
    if (ping)
    {
        in.slot = 8;
        in.fire = true;
    }
    if (g.kind == "hup")
    {
        in.slot = 12;
        in.fire = s.devices.empty() && s.elapsed > 1.1;
        if (!g.prop.empty())
            aim = {1, 0, -2};
        else
        {
            aim = {1, 0, -1};
            travel = s.player.x < -2 ? V{1, 0} : V{};
        }
    }
    if (g.id == "door" || g.kind == "root")
        in.root = true;
    if (g.id == "dark" && !s.slow)
        in.stop = true;
    if (aim.len() < .001)
        aim = travel;
    double a = atan2(aim.y, aim.x);
    in.dx = std::remainder(a - s.yaw, tau);
    in.dy = atan2(aim.z, aim.flat().len()) - s.pitch;
    in.forward = travel.dot(dir(a));
    in.right = travel.dot(dir(a + tau / 4));
    return in;
}

// One fixed simulation step, shared by the portable test and the Development pawn.
// Stop immediately on a skipped objective, death, invalid pose or stalled mission.
struct Playthrough
{
    int singleDistrict = -1;
    int ticks = 0;
    int objectives = 0;
    int kills = 0;
    enum class Result { Playing, Next, Passed, Failed };

    Result advance(Session& s)
    {
        const int goals = int(s.mission().goals.size());
        const int before = s.step;
        if ((singleDistrict >= 0 && singleDistrict != s.level) || story().size() != 7 ||
            before < 0 || before >= goals || (!ticks && before != 0) ||
            ticks >= 60 * 360 || s.dead || s.won)
            return Result::Failed;
        const Input in = playthroughInput(s);
        if (!std::isfinite(in.forward) || !std::isfinite(in.right) || !std::isfinite(in.dx) ||
            !std::isfinite(in.dy))
            return Result::Failed;
        s.tick(1. / 60, in);
        ++ticks;
        if (s.dead || !std::isfinite(s.health) || !std::isfinite(s.yaw) || !std::isfinite(s.pitch) ||
            !std::isfinite(s.player.len()) || !std::isfinite(s.velocity.len()) ||
            s.step < before || s.step > before + 1 || s.step >= goals)
            return Result::Failed;
        if (!s.won)
            return Result::Playing;
        if (before != goals - 1)
            return Result::Failed;
        objectives += goals;
        kills += s.kills;
        ticks = 0;
        if (singleDistrict >= 0)
            return Result::Passed;
        if (s.level + 1 < int(story().size()))
            return Result::Next;
        return objectives == 49 ? Result::Passed : Result::Failed;
    }
};
} // namespace sk
