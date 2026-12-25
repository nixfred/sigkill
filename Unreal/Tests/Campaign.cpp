#include "Session.h"
#include "Playthrough.h"
#include "District.h"
#include <cassert>
#include <iostream>
#include <limits>
using namespace sk;

static void checkBenchmark()
{
    FrameTimes times;
    times.add(0);
    times.add(-.01);
    times.add(std::numeric_limits<double>::quiet_NaN());
    times.add(std::numeric_limits<double>::infinity());
    assert(!times.count() && !times.meanFps() && !times.worstMs() && !times.p95Ms() && !times.stalls());
    times.add(.15);
    times.add(.1);
    times.add(.1001);
    for (int i = 0; i < 17; ++i)
        times.add(.01);
    assert(times.count() == 20 && times.stalls() == 2);
    assert(std::abs(times.meanFps() - 20 / .5201) < 1e-6);
    assert(std::abs(times.p95Ms() - 100.1) < 1e-6 && times.worstMs() == 150);
    times.samples.clear();
    times.add(.05);
    assert(times.p95Ms() == 50 && times.stalls() == 0);

    Session s;
    Playthrough test;
    test.singleDistrict = 6;
    s.begin(0);
    assert(test.advance(s) == Playthrough::Result::Failed);
    s.begin(6);
    auto result = Playthrough::Result::Playing;
    while (result == Playthrough::Result::Playing)
        result = test.advance(s);
    assert(result == Playthrough::Result::Passed && s.won && test.objectives == 6);
    // A full campaign must never pass after playing the final mission alone.
    test = {};
    s.begin(6);
    do
        result = test.advance(s);
    while (result == Playthrough::Result::Playing);
    assert(result == Playthrough::Result::Failed && s.won);
}

static void checkQualityPreview()
{
    using Act = QualityPreview::Action;
    QualityPreview p;
    assert(!p.active() && p.secondsLeft(0) == 0);
    assert(p.update(0, -1, false, false, 1) == Act::None && !p.active());
    assert(p.update(3, 1, false, false, 1) == Act::None && !p.active());
    assert(p.update(1, 1, false, false, 10) == Act::Preview && p.target == 2);
    assert(p.secondsLeft(10.01) == 12 && p.secondsLeft(21.99) == 1 && p.secondsLeft(22) == 0);
    assert(p.update(1, 1, false, false, 15) == Act::Preview && p.target == 3 && p.deadline == 27);
    assert(p.update(1, 1, false, false, 16) == Act::None && p.deadline == 27);
    assert(p.update(1, -1, false, false, 17) == Act::Preview && p.target == 2);
    assert(p.update(1, -1, false, false, 18) == Act::Revert && !p.active());
    assert(p.update(2, -1, false, false, 30) == Act::Preview && p.target == 1);
    assert(p.update(2, 0, true, false, 41.99) == Act::Keep && !p.active());
    assert(p.update(2, 1, false, false, 50) == Act::Preview);
    assert(p.update(2, 0, true, true, 55) == Act::Revert && !p.active());
    assert(p.update(2, 1, false, false, 60) == Act::Preview);
    assert(p.update(2, 0, true, false, 72) == Act::Revert && !p.active());
    assert(p.update(-1, 1, false, false, 80) == Act::Preview && p.target == 2);
    assert(p.update(-1, 0, false, false, 95) == Act::Revert && !p.active());
}

static void checkLook()
{
    auto near = [](double a, double b) { return std::abs(a - b) < 1e-12; };
    LookSettings look;
    Input in;
    in.forward = .75;
    in.aim = true;
    look.apply(in, 100, 40, 0, 0, .02);
    assert(look.mousePercent == 100 && !look.invertY);
    assert(near(in.dx, .22) && near(in.dy, -.088));
    look.setSensitivity(-50);
    assert(look.mousePercent == 10);
    look.setSensitivity(500);
    assert(look.mousePercent == 300);
    look.setSensitivity(250);
    look.apply(in, 50, -20, 1, -.5, .1);
    assert(near(in.dx, .275 + .262) && near(in.dy, .11 - .131));
    const Input mixed = in;
    look.invertY = true;
    look.apply(in, 50, -20, 1, -.5, .1);
    assert(near(in.dx, mixed.dx) && near(in.dy, -mixed.dy));
    assert(in.forward == .75 && in.aim);
}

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

static void checkOpening()
{
    auto valid = [](const Geometry& g)
    {
        for (const Piece& p : g.parts)
        {
            assert(p.size.x > 0 && p.size.y > 0 && p.size.z > 0 && p.skin < Count);
            assert(std::isfinite(p.p.len() + p.size.len() + p.pitch + p.yaw + p.roll));
        }
    };
    Geometry city;
    city.shaft();
    assert(city.parts.size() > 5000);
    valid(city);
    Session s;
    s.begin(0);
    assert(!Opening::fire(103.99, true) && Opening::fire(104, true));
    assert(!Opening::fire(107.19, false) && Opening::fire(107.2, false));
    assert((Opening::camera(70).eye - s.eye()).len() < .001);
    V previous = Opening::camera(0).eye;
    for (int frame = 1; frame <= Opening::End * 60; frame++)
    {
        double time = frame / 60.;
        auto cam = Opening::camera(time);
        assert(std::isfinite(cam.eye.len() + cam.pitch + cam.yaw));
        assert((cam.eye - previous).len() < .6 && cam.eye.z > 1.4);
        previous = cam.eye;
        Geometry animation;
        animation.animate(s, time, Opening::fire(time, false));
        valid(animation);
        if (time == 93.6)
        {
            assert(animation.parts.size() > 100);
            assert(std::any_of(animation.parts.begin(), animation.parts.end(), [](auto& part)
                               { return part.skin == Crimson && (part.p - V{-19.6, 0, 1.65}).len() < .01; }));
        }
        if (time == 104)
            assert(animation.parts.size() > 200);
        if (time == 111)
            assert(animation.parts.empty());
    }
    std::cout << "Opener: complete camera and geometry run at 60 Hz\n";
}

static void checkIce()
{
    Session s;
    s.begin(0, true);
    s.nextJob = 1000;
    s.clock = 15;
    s.tick(.01, {});
    assert(s.pickups.size() == 1 && s.pickups[0].slot == 0);
    s.player = s.pickups.front().pos;
    s.tick(.01, {});
    assert(s.programs[0] == 2 && s.pickups.empty());
    s.player = {-24, 0, 0};
    for (auto& w : story()[5].waves)
        if (w.kind == "black")
            s.spawn(w, 0);
    assert(s.enemies.size() == 1);
    auto& e = s.enemies.front();
    e.pos = {-23, 0, 2.2};
    for (int i = 0; i < 120; i++)
    {
        s.tick(.05, {});
        assert(!s.dead);
        Geometry view;
        view.daemon(e, s);
        for (auto& p : view.parts)
            assert(std::isfinite(p.p.len() + p.size.len()) && p.size.x > 0 && p.size.y > 0 && p.size.z > 0);
    }
    assert(s.blackout == 1 && e.tell < .001);
    s.hurt = 1;
    Session fatal = s;
    fatal.tick(.05, {});
    fatal.tick(.05, {});
    assert(fatal.dead);
    e.pos = {-20, 0, 2.2};
    s.tick(.01, {});
    s.damage(e, 10000, 2);
    s.damage(e, 500, -2);
    assert(e.hp == 9999 && e.seals == 2);
    s.breaker = 1;
    s.runBreaker();
    assert(s.exploit == 6 && !s.programs[1]);
    s.breaker = 0;
    s.runBreaker();
    assert(s.programs[0] == 2);
    for (int i = 0; i < 8; i++)
        s.tick(.05, {});
    s.runBreaker();
    s.damage(e, 100, -2);
    assert(!s.dead && e.seals == 1 && e.mend == 12 && e.reel > 0 && s.programs[0] == 1);
    Session repair = s;
    repair.cloak = 20;
    for (int i = 0; i < 241; i++)
        repair.tick(.05, {});
    assert(repair.enemies.front().seals == 2);
    for (int i = 0; i < 28; i++)
        s.tick(.05, {});
    assert((s.eye() - e.pos).len() > 4.5);
    s.runBreaker();
    assert(s.programs[0] == 1);
    while ((s.eye() - e.pos).len() > 4.5 && !s.dead && s.exploit > 0)
        s.tick(.05, {});
    s.runBreaker();
    assert(e.hp <= 0 && s.kills == 1 && s.programs[0] == 0);
    for (int i = 0; i < 31; i++)
        s.tick(.05, {});
    assert(!s.dark && s.blackout == 0);
    s.breaker = 2;
    s.runBreaker();
    assert(s.cloak == 5);
    Input fire;
    fire.fire = true;
    s.tick(.05, fire);
    assert(s.cloak <= 0);
    for (int i = 0; i < 8; i++)
        s.tick(.05, {});
    s.breaker = 3;
    s.runBreaker();
    s.tick(.05, {});
    assert(s.decoy > 0 && s.ghost.x > s.player.x);
}

static void checkAudit()
{
    Session s;
    s.begin(0, true);
    s.nextJob = 1000;
    s.spawn(story()[0].waves[0], 0);
    s.spawn(story()[1].waves[7], 0);
    s.spawn(story()[2].waves[0], 0);
    s.spawn(story()[2].waves[0], 1);
    auto& foes = s.enemies;
    assert(foes[1].parent == foes[0].pid() && foes[2].parent == foes[0].pid() && foes[3].parent == foes[2].pid());
    Input visor;
    visor.audit = true;
    s.tick(.01, visor);
    assert(s.audit);
    Session mission = s;
    mission.arena = false;
    mission.sever(mission.enemies[0]);
    assert(mission.enemies[1].parent == 1 && mission.enemies[1].fuse == 0);
    s.damage(foes[0], 10000, 0);
    for (int i = 0; i < 8; i++)
        s.tick(.05, {});
    assert(foes.size() == 3);
    s.tick(.05, {});
    assert(foes.size() == 1 && foes[0].fuse > 0);
    for (int i = 0; i < 9; i++)
        s.tick(.05, {});
    assert(foes.empty() && s.kills == 1 && s.rail == 1);
    for (auto type : {"pulse", "sink", "spawn", "derezz", "sever", "rail", "incoming", "shotgun", "shot"})
        s.addFx({1, 0, 2}, {1, 0, 5}, type, .42);
    for (double phase : {1., .5, .001})
    {
        for (auto& fx : s.effects)
            fx.left = phase * fx.duration;
        Geometry view;
        view.animate(s, 0, false);
        for (auto& p : view.parts)
            assert(std::isfinite(p.p.len() + p.size.len() + p.pitch + p.yaw + p.roll) && p.size.x > 0 &&
                   p.size.y > 0 && p.size.z > 0);
    }
}

// Exercise mission triggers deterministically, without depending on enemy aim or player pathfinding.
// Use the public movement and weapon inputs for the independent combat checks below.
int main()
{
    checkBenchmark();
    checkQualityPreview();
    checkLook();
    checkArsenal();
    checkOpening();
    checkIce();
    checkAudit();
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
        Session preview = s;
        Geometry::pose(preview, i);
        constexpr const char* goalsByScene[] = {"pack", "queue", "cores", "hunter", "elites", "dark", "nine"};
        assert(preview.goal().id == goalsByScene[i]);
        assert(!preview.enemies.empty() && preview.queue.empty() && preview.effects.empty());
        assert(preview.guns[preview.weapon].owned && preview.player.z == preview.floor(preview.player.x));
        Geometry still;
        still.animate(preview, 0, false);
        for (auto& p : still.parts)
            assert(std::isfinite(p.p.len() + p.size.len()) && p.size.x > 0 && p.size.y > 0 && p.size.z > 0);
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
