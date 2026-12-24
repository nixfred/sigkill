#include "Session.h"
#include "District.h"
#include <cassert>
#include <iostream>
using namespace sk;

// Keep the viewmodels in front of the near plane, even looking nearly straight up or down.
static void checkArsenal()
{
    Session s;
    s.begin(0, true);
    std::set<std::vector<long>> shapes;
    for (int weapon = 0; weapon < 13; ++weapon)
    {
        s.weapon = weapon;
        for (double pitch : {0., -1.55, 1.55})
        {
            s.pitch = pitch;
            for (double ads : {0., 1.})
            {
                s.ads = ads;
                Geometry view;
                view.animate(s, 0, false);
                assert(!view.parts.empty() && view.parts.size() <= 220);
                std::vector<long> shape;
                for (const Piece& piece : view.parts)
                {
                    assert(piece.size.x > 0 && piece.size.y > 0 && piece.size.z > 0);
                    assert(std::isfinite(piece.p.len() + piece.size.len() + piece.pitch + piece.yaw + piece.roll));
                    const V offset = piece.p - s.eye();
                    assert(offset.dot(dir(s.yaw, s.pitch)) > .1);
                    for (double value : {offset.x, offset.y, offset.z, piece.size.x, piece.size.y, piece.size.z})
                        shape.push_back(std::lround(value * 10000));
                }
                if (pitch == 0 && ads == 0)
                    assert(shapes.insert(shape).second);
            }
        }
    }
    assert(shapes.size() == 13);
}

// Exercise mission triggers deterministically, without depending on enemy aim or player pathfinding.
// Use the public movement and weapon inputs for the independent combat checks below.
int main()
{
    checkArsenal();
    assert(story().size() == 7 && arsenal().size() == 13 && credits().size() == 20);
    int goals = 0, logs = 0, lines = 0, waves = 0;
    for (int i = 0; i < 7; i++)
    {
        Session s;
        s.begin(i);
        auto& m = s.mission();
        Geometry scene;
        scene.district(s);
        assert(scene.parts.size() > 3000);
        std::cout << scene.parts.size() << " static instances ";
        for (auto& w : m.waves)
            s.spawn(w, 0);
        scene.animate(s, 0, false);
        for (auto& p : scene.parts)
        {
            assert(std::isfinite(p.p.len() + p.size.len() + p.pitch + p.yaw + p.roll));
            assert(p.size.x > 0 && p.size.y > 0 && p.size.z > 0 && p.skin < Count);
        }
        s.begin(i);
        std::cout << m.id << std::endl;
        logs += m.logs.size();
        lines += m.lines.size();
        waves += m.waves.size();
        for (int frame = 0; frame < 20000 && !s.won && !s.dead; frame++)
        {
            auto& g = s.goal();
            if (!s.elapsed)
            {
                goals++;
                std::cout << " " << g.id << std::flush;
            }
            Input in;
            if (g.kind == "reach" || g.kind == "log")
                s.player = s.destination();
            if (g.kind == "root" || g.id == "door")
                in.root = true;
            if (g.kind == "hup" && s.devices.empty())
            {
                in.slot = 12;
                in.fire = true;
                s.pitch = -1.45;
                if (g.prop.empty())
                    s.player = {-1, 0, s.floor(-1)};
                else
                    s.player = s.destination();
            }
            for (auto& e : s.enemies)
            {
                if (e.hp <= 0)
                    continue;
                if (e.kind() == "shell")
                {
                    if (g.id == "term")
                        s.damage(e, 15, 1);
                    if (s.step >= 3 && s.rail == 3)
                    {
                        s.rail = 0;
                        s.damage(e, 1000, 2);
                    }
                }
                else if (g.kind != "hup" && (!e.asleep || e.wave->id.starts_with("rain_")))
                {
                    if (e.asleep)
                        in.slot = 8, in.fire = true;
                    else if (e.kind() != "parent" || g.id == "parent")
                        s.damage(e, 100, 0);
                }
            }
            s.tick(.05, in);
        }
        std::cout << " " << s.clock << "s" << std::endl;
        assert(!s.dead && s.won);
        assert(!s.canExit());
        for (int j = 0; j < 3000 && !s.canExit(); j++)
            s.tick(.05, {});
        assert(s.canExit());
        if (i == 6)
            assert(s.hits == 5 && s.style == "all" && s.caption == "...welcome back.");
    }
    assert(goals == 49 && lines == 144 && logs == 24 && waves == 66);
    Session s;
    s.begin(0);
    Input fire;
    fire.fire = true;
    s.spawn(story()[0].waves[0], 0);
    s.enemies.front().pos = {-15, 0, 1.65};
    for (int i = 0; i < 24; i++)
        s.tick(.02, fire);
    assert(s.kills == 1 && s.rail == 1);
    fire.slot = 2;
    s.tick(.02, fire);
    assert(s.weapon == 0);
    s.begin(0, true);
    s.rail = 3;
    for (double x : {-19., -15., -10.})
    {
        s.spawn(story()[0].waves[0], 0);
        s.enemies.back().pos = {x, 0, 1.65};
    }
    s.cover.push_back({{-12, 0, 1.65}, {.5, 2, 2}});
    s.combat(.01, fire);
    assert(s.kills == 2 && s.rail == 2 && s.enemies.back().hp > 0);
    s.begin(0, true);
    for (int i = 0; i < 13; i++)
    {
        fire.slot = i;
        s.tick(.02, fire);
        assert(s.weapon == i);
    }
    s.health = 0;
    s.tick(.02, {});
    assert(s.dead);
    s.begin(4);
    assert(!s.dead && s.health == 100);
    Input run;
    run.forward = 1;
    for (int i = 0; i < 60; i++)
        s.tick(1. / 60, run);
    assert(s.player.x > -18 && s.player.x < -16);
    run.slide = true;
    s.tick(.016, run);
    assert(s.slide > 0);
    run.jump = true;
    s.tick(.016, run);
    assert(s.player.z > 0);
    std::cout << "PASS: 7 missions, 49 objectives, 144 lines, 24 logs, 66 waves, 13 weapons\n";
}
