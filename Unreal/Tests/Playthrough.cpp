#include "Session.h"
#include <iostream>
using namespace sk;

// The bot reads the world like a HUD. Only controller inputs cross back into the game.
static Input control(const Session& s)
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

int main()
{
    int failures = 0;
    for (int m = 0; m < 7; m++)
    {
        Session s;
        s.begin(m);
        int step = -1;
        for (int frame = 0; frame < 60 * 360 && !s.dead && !s.won; frame++)
        {
            if (step != s.step)
            {
                step = s.step;
                std::cout << " " << s.goal().id;
            }
            s.tick(1. / 60, control(s));
        }
        std::cout << "\n"
                  << s.mission().id << " " << s.clock << " s, " << s.kills << " kills, " << s.health << " HP";
        if (!s.won)
        {
            failures++;
            std::cout << " STOP at " << s.goal().id << " (" << s.progress << ") x " << s.player.x << " y "
                      << s.player.y << ".";
            for (auto& e : s.enemies)
                std::cout << " " << e.wave->id << "(" << e.hp << ")";
        }
        std::cout << std::endl;
    }
    return failures;
}
