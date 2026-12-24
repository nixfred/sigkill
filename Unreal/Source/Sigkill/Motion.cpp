#include "District.h"
namespace sk
{
void Geometry::animate(const Session& s, double intro, bool shot)
{
    const V up{0, 0, 1}, right{0, 1, 0}, forward{1, 0, 0};
    const double t = intro > 0 ? intro : s.clock;
    if (intro > 70 && !shot)
    {
        Foe copy{&story()[0].waves[0], {-17, 0, 1.3}, 1, 100, 1.1};
        daemon(copy, s);
    }
    if (!intro)
    {
        for (auto& e : s.enemies)
            daemon(e, s);
        if (!s.arena)
        {
            for (auto& l : s.mission().logs)
                if (!s.read.count(l.id))
                {
                    V p = s.point(l.at);
                    box(p + up * .64, {.5, .83, 1.28}, Chrome);
                    box(p + up * 1.42, {.24, 1.15, .68}, Night, 0, -.17);
                    for (int j = 0; j < 6; j++)
                        box(p + up * (1.23 + j * .074) - forward * .21, {.028, .4 + .28 * sin(j + t), .024}, Jade);
                }
            if (s.goal().kind == "reach" || s.goal().kind == "log" || s.goal().prop == "shell")
            {
                V p = s.destination();
                hoop(p + up * .042, forward, right, 1.16, .052, Mint, 6, t * .35);
                hoop(p + up * (2.6 + .13 * sin(t * 4)), dir(t), up, .47, .045, Mint, 4);
            }
            if (s.level == 4 && s.root <= 0)
                for (int i = -16; i <= 16; i++)
                    box({23., double(i), 2}, {.09, .04, 4}, Gold);
        }
    }
    if (s.style != "tron" || s.scan)
    {
        bool code = s.style == "matrix" || s.style == "all" || s.scan;
        for (int i = 0; i < (code ? 275 : 1100); i++)
        {
            double x = fmod(i * 31.9973, 68.) - 34, y = fmod(i * 17.12, 38.) - 19;
            double z = s.floor(x) + 21 - fmod(i * 12.334 + t * (code ? 3. + i % 3 : 17. + i % 5), 21.);
            if (code)
            {
                if (std::abs(y) < 7 && std::abs(x) < 22)
                    continue;
                for (int j = 0; j < 7; j++)
                {
                    V p{x, y, z + j * .39};
                    int n = (i * 17 + j + int(t * 7)) % 16;
                    box(p, {.012, .022, .21}, j ? Jade : Arc);
                    if (n & 1)
                        box(p + right * .071 + up * .095, {.012, .14, .02}, Jade);
                    if (n & 2)
                        box(p + right * .14, {.012, .022, .21}, Jade);
                    if (n & 4)
                        box(p + right * .071 - up * .095, {.012, .14, .02}, Jade);
                    if (n & 8)
                        box(p + right * .071, {.012, .14, .02}, Jade);
                }
            }
            else
                box({x, y, z}, {.006, .006, .22}, i % 9 ? Chrome : Ice, 0, .12);
        }
    }
    for (auto& d : s.devices)
    {
        box(d.pos, {.25, .25, .25}, Chrome, t, 0, .6);
        hoop(d.pos, forward, right, .25, .033, d.slot == 11 ? Rose : Gold, 8, t);
    }
    if (s.decoy > 0)
        hoop(s.ghost + up, dir(t), up, .9, .07, Mint, 6, t);
    for (auto& fx : s.effects)
    {
        double u = 1 - fx.left / fx.duration;
        if (fx.type == "derezz")
        {
            for (int j = 0; j < 84; j++)
            {
                V v = dir(j * 2.4, asin((j + .5) / 42 - 1));
                double d = (1 - u) * (.04 + .025 * (j % 5));
                V p = fx.a + v * (.35 + u * (1 + j % 4)) - up * (2 * u * u);
                box(p, {d, d, d}, j % 3 ? Crimson : Mint, j + u * 8, u * 11);
            }
        }
        else if (fx.type == "spawn" || fx.type == "pulse" || fx.type == "sink")
        {
            double r = fx.type == "spawn" ? 1 - u : fx.b.x * (fx.type == "sink" ? 1 - u : u);
            hoop(fx.a, forward, right, r, .055, fx.type == "sink" ? Rose : Mint, 40);
        }
        else
            strut(fx.a, fx.b, (fx.type == "rail" ? .15 : .035) * (1 - u), fx.type == "incoming" ? Crimson : Arc);
    }
    // First person receiver. A common chassis carries different barrels, contacts and charge indicators.
    if ((intro > 0 && intro < 95) || shot || s.dead)
        return;
    int w = intro ? 2 : s.weapon;
    double a = s.yaw, b = s.pitch + s.kick * .038;
    V f = dir(a, b), y = dir(a + tau * .25), z = dir(a, b + tau * .25);
    double drop = s.reload > 0 ? .12 : 0;
    double bob = .003 * s.velocity.flat().len() * sin(s.age * 11);
    V p = s.eye() + f * (.56 - s.kick * .042) + y * (.245 - .24 * s.ads) + z * (-.131 + .053 * s.ads + bob - drop);
    double barrel = w == 2 ? .72 : w == 4 || w == 1 ? .31 : .46;
    Skin lamp = w == 1 || w == 12 ? Rose : w == 6 || w == 7 ? Gold : w == 9 ? Ice : Mint;
    auto part = [&](double x, double lateral, double h, V extent, Skin m, double roll = 0)
    { box(p + f * x + y * lateral + z * h, extent, m, a, b, roll); };
    const double phase = t;
    const double kickBack = s.kick * .048;
    const double pulse = .5 + .5 * std::sin(phase * 6.5);
    const bool cursorOn = std::sin(phase * 7.0) > -.25;

    auto pos = [&](double x, double lat, double h) -> V { return p + f * x + y * lat + z * h; };
    auto boxA = [&](double x, double lat, double h, V ext, Skin sk, double dYaw, double dPitch, double roll = 0)
    { box(pos(x, lat, h), ext, sk, a + dYaw, b + dPitch, roll); };
    auto bar = [&](double x0, double l0, double h0, double x1, double l1, double h1, double d, Skin sk)
    { strut(pos(x0, l0, h0), pos(x1, l1, h1), d, sk); };
    auto ring = [&](double x, double lat, double h, double rad, double wid, Skin sk, int segs, double spin = 0)
    { hoop(pos(x, lat, h), y, z, rad, wid, sk, segs, spin); };

    // Shared worn-gunmetal receiver core (kept low on centerline for clean ADS sightline)
    part(.01, 0, -.002, {.37, .122, .106}, Obsidian);
    part(.02, 0, -.058, {.33, .096, .032}, Night);
    part(.01, 0, .051, {.34, .082, .016}, Night);
    for (int side : {-1, 1})
    {
        part(-.03, .064 * side, .004, {.28, .018, .056}, Obsidian);
        part(-.04, .072 * side, -.018, {.22, .010, .022}, Chrome);
        part(-.02, .068 * side, .028, {.26, .008, .007}, lamp);
        part(-.08, .050 * side, .056, {.16, .014, .011}, Night);
        // Low-profile rear sight ears framing the ADS channel
        part(-.152, .036 * side, .065, {.024, .010, .016}, Obsidian);
        part(-.156, .036 * side, .067, {.007, .005, .007}, lamp);
    }

    // Reciprocating right-side bolt carrier and charging lug
    part(-.02 - kickBack * 1.15, .069, .014, {.082, .016, .022}, Chrome);
    part(-.05 - kickBack * 1.15, .084, .016, {.018, .022, .012}, Obsidian);

    // Rear pistol grip and trigger guard
    boxA(-.072, 0, -.112, {.076, .062, .148}, Obsidian, 0, -.26, 0);
    boxA(-.076, 0, -.116, {.046, .068, .112}, Night, 0, -.26, 0);
    part(.028, 0, -.092, {.088, .028, .009}, Night);
    part(.068, 0, -.074, {.010, .028, .042}, Night);

    // Rear receiver bezel and iconic >_ terminal prompt
    part(-.176, 0, -.001, {.018, .106, .096}, Night, tau / 8);
    ring(-.188, 0, .000, .047, .005, Chrome, 6, tau / 12);
    bar(-.193, -.021, .014, -.193, -.004, .001, .0042, lamp);
    bar(-.193, -.021, -.012, -.193, -.004, .001, .0042, lamp);
    part(-.193, .015, -.011, {.004, .021, .0042}, cursorOn ? lamp : Jade);

    // Top rail charge indicators (s.rail)
    for (int idx = 0; idx < 3; ++idx)
        part(-.124 + .031 * idx, 0, .061, {.020, .040, .005}, s.rail > idx ? lamp : Night);

    // Per-weapon foregrip anchor and muzzle flash position
    double gripX;
    double gripH;
    double muzzleX;

    switch (w)
    {
    case 1: // SIGTERM: compact scattergun
    {
        gripX = .18;
        gripH = -.054;
        muzzleX = .24 + barrel * .72;
        part(.24, 0, .004, {barrel, .142, .086}, Obsidian);
        part(.26, 0, .046, {barrel * .88, .116, .016}, Night);
        for (int side : {-1, 1})
        {
            part(.25, .076 * side, .006, {barrel * .92, .016, .062}, Chrome);
            for (int fin = 0; fin < 5; ++fin)
                part(.16 + fin * .036, .084 * side, .006, {.012, .008, .044}, fin % 2 == 0 ? lamp : Night);
            part(.25, .054 * side, .054, {barrel * .76, .012, .014}, Obsidian);
        }
        // Wide horizontal duckbill muzzle diffuser
        part(.24 + barrel * .56, 0, .004, {.064, .166, .054}, Chrome);
        part(.25 + barrel * .62, 0, .004, {.024, .148, .032}, Night);
        part(.25 + barrel * .58, 0, .034, {.044, .136, .008}, lamp);
        // Side-mounted horizontal magazine jutting right
        part(.11, .116, -.024, {.084, .118, .044}, Obsidian);
        part(.11, .122, -.024, {.068, .106, .010}, lamp);
        // Compact vertical stubby foregrip
        part(.18, 0, -.074, {.040, .038, .076}, Night);
        break;
    }
    case 2: // SIGKILL rail rifle: long open twin-rail electromagnetic accelerator
    {
        gripX = .26;
        gripH = -.052;
        muzzleX = .18 + barrel * .96;
        const double railSpread = .052 + s.kick * .011;
        // Heavy rear capacitor pack
        part(-.06, 0, .016, {.16, .146, .072}, Obsidian);
        part(-.06, 0, .044, {.12, .152, .012}, lamp);
        // Long twin split rails with wide open plasma channel down the center
        for (int side : {-1, 1})
        {
            part(.18 + barrel * .46, railSpread * side, .012, {barrel, .030, .056}, Obsidian);
            part(.18 + barrel * .46, (railSpread + .018) * side, .012, {barrel * .94, .010, .024}, Chrome);
            part(.18 + barrel * .46, (railSpread - .015) * side, .024, {barrel * .92, .008, .010}, lamp);
            part(.18 + barrel * .42, (railSpread - .012) * side, -.024, {barrel * .86, .014, .014}, Night);
        }
        // Central exposed plasma acceleration rod
        part(.18 + barrel * .44, 0, .004, {barrel * .88, .016, .016}, s.kick > .3 ? Arc : Mint);
        // 6 sequential pulsing capacitor accelerator fins along the rails
        for (int fin = 0; fin < 6; ++fin)
        {
            const double fx = .24 + fin * (barrel * .135);
            const bool lit = std::sin(phase * 10.0 - fin * .95) > .15;
            for (int side : {-1, 1})
            {
                part(fx, (railSpread + .026) * side, .014, {.024, .024, .076}, Obsidian);
                part(fx, (railSpread + .034) * side, .014, {.012, .008, .054}, lit ? lamp : Jade);
            }
            part(fx, 0, -.036, {.020, railSpread * 2.1, .016}, Chrome);
        }
        break;
    }
    case 3: // Fork bomb: chunky rotary-drum cluster launcher
    {
        gripX = .28;
        gripH = -.058;
        muzzleX = .26 + barrel * .68;
        const double drumSpin = phase * .75 + s.kick * .9;
        // Wide-bore stubby launcher barrel
        part(.24 + barrel * .34, 0, .006, {barrel * .68, .106, .106}, Obsidian, tau / 8);
        ring(.24 + barrel * .66, 0, .006, .060, .012, Chrome, 8, tau / 16);
        part(.24 + barrel * .66, 0, .006, {.022, .072, .072}, Night, tau / 8);
        // Exposed 4-chamber revolving cluster drum
        part(.14, 0, -.016, {.132, .048, .048}, Chrome, drumSpin);
        for (int idx = 0; idx < 4; ++idx)
        {
            const double ang = drumSpin + idx * (tau * .25);
            const double clat = std::cos(ang) * .054;
            const double ch = -.016 + std::sin(ang) * .054;
            part(.14, clat, ch, {.124, .044, .044}, Obsidian, ang);
            part(.14, clat * 1.08, ch, {.088, .016, .016}, idx % 2 == 0 ? lamp : Jade, ang);
        }
        // Top frame bridge and folding ladder sight posts (wide of centerline)
        for (int side : {-1, 1})
        {
            part(.18, .054 * side, .052, {.26, .014, .014}, Chrome);
            part(.28, .048 * side, .062, {.012, .009, .026}, lamp);
        }
        part(.28, 0, -.058, {.11, .054, .034}, Night);
        break;
    }
    case 4: // fork() shotgun: heavy side-by-side twin-bore combat pump shotgun
    {
        const double pumpSlide = s.kick * .075;
        gripX = .26 - pumpSlide;
        gripH = -.052;
        muzzleX = .26 + barrel * .92;
        // Twin heavy side-by-side octagonal barrels + top rib
        for (int side : {-1, 1})
        {
            part(.24 + barrel * .46, .036 * side, .016, {barrel * .98, .058, .058}, Obsidian, tau / 8);
            part(.24 + barrel * .90, .036 * side, .016, {.046, .064, .064}, Chrome, tau / 8);
            // Serrated twin breacher fork prongs
            part(.24 + barrel * 1.02, .044 * side, .034, {.056, .010, .014}, Chrome);
            part(.24 + barrel * 1.02, .044 * side, -.002, {.056, .010, .014}, Chrome);
            // Breech shell-status lights
            part(.09, .052 * side, .044, {.028, .012, .008}, lamp);
        }
        part(.24 + barrel * .44, 0, .046, {barrel * .90, .024, .012}, Night);
        // Under-barrel magazine tube + reciprocating ribbed pump forend
        part(.24 + barrel * .42, 0, -.036, {barrel * .88, .044, .044}, Chrome, tau / 8);
        part(gripX, 0, -.044, {.168, .086, .054}, Obsidian);
        for (int rib = 0; rib < 5; ++rib)
            part(gripX - .064 + rib * .032, 0, -.044, {.012, .094, .058}, rib == 2 ? lamp : Night);
        break;
    }
    case 5: // grep seeker: smart-lock rifle with oscillating scanner pod & guide rings
    {
        gripX = .24;
        gripH = -.050;
        muzzleX = .22 + barrel * .86;
        const double scanYaw = std::sin(phase * 3.4) * .22;
        // Sleek tapered needle barrel
        part(.22 + barrel * .42, 0, .008, {barrel * .90, .056, .056}, Obsidian, tau / 8);
        part(.22 + barrel * .46, 0, .008, {barrel * .86, .022, .022}, Chrome, tau / 8);
        // 3 floating seeker guide rings along the needle barrel
        for (int idx = 0; idx < 3; ++idx)
        {
            const double rx = .28 + idx * (barrel * .24);
            const double rr = .044 - idx * .005;
            ring(rx, 0, .008, rr, .007, idx == 2 ? lamp : Chrome, 8, phase * (1.8 + idx * .7));
        }
        // Asymmetric right-side smart optical scanner pod (oscillating)
        boxA(.16, .092, .028, {.142, .056, .058}, Obsidian, scanYaw, 0, 0);
        boxA(.23, .092, .028, {.014, .042, .042}, Glass, scanYaw, 0, 0);
        boxA(.236, .092, .028, {.008, .018, .018}, lamp, scanYaw, 0, 0);
        // Right-side angled telemetry antenna fin
        boxA(.06, .098, .058, {.014, .052, .072}, Night, 0, -.32, .35);
        boxA(.06, .106, .064, {.008, .010, .064}, lamp, 0, -.32, .35);
        // Under-barrel telemetry rail
        part(.24, 0, -.046, {.22, .048, .028}, Night);
        break;
    }
    case 6: // rm -rf cannon: massive industrial siege erasure cannon (Gold)
    {
        gripX = .24;
        gripH = -.072;
        muzzleX = .24 + barrel * .82;
        const double pistonBack = s.kick * .065;
        // Heavy boxy armoured blast shroud
        part(.22 + barrel * .34, 0, -.004, {barrel * .84, .168, .122}, Obsidian);
        part(.22 + barrel * .36, 0, -.068, {barrel * .74, .134, .042}, Night);
        // Cruciform flared demolition muzzle cowling
        for (int side : {-1, 1})
        {
            part(.22 + barrel * .78, .078 * side, -.004, {.076, .034, .142}, Chrome);
            // Oversized hydraulic recoil pistons on upper flanks
            part(.20 - pistonBack, .096 * side, .036, {.26, .032, .032}, Chrome, tau / 8);
            part(.10, .096 * side, .036, {.14, .044, .044}, Obsidian);
            // Hazard Gold/Crimson overpressure vents
            for (int v = 0; v < 4; ++v)
                part(.16 + v * .058, .088 * side, -.020, {.024, .010, .048},
                     v == 3 && pulse > .5 ? Crimson : lamp);
        }
        // Wide glowing inner erasure maw
        part(.22 + barrel * .74, 0, -.004, {.042, .112, .086}, Night);
        part(.22 + barrel * .72, 0, -.004, {.024, .084, .056}, s.kick > .4 ? Arc : lamp);
        // Heavy belly capacitor
        part(.24, 0, -.084, {.22, .094, .040}, Obsidian);
        part(.24, 0, -.092, {.16, .064, .012}, lamp);
        break;
    }
    case 7: // cron mines: wide flat horizontal mine-disk dispenser (Gold)
    {
        gripX = .24;
        gripH = -.054;
        muzzleX = .24 + barrel * .76;
        // Wide flat mail-slot dispenser chassis
        part(.22 + barrel * .34, 0, -.004, {barrel * .82, .162, .064}, Obsidian);
        part(.22 + barrel * .36, 0, .028, {barrel * .76, .126, .012}, Glass);
        // Horizontal slot muzzle chute
        part(.22 + barrel * .76, 0, -.004, {.046, .178, .052}, Chrome);
        part(.24 + barrel * .78, 0, -.004, {.018, .148, .022}, Night);
        // Right-canted external rack holding 3 cron mines
        part(.18, .112, .014, {.26, .062, .014}, Night);
        for (int idx = 0; idx < 3; ++idx)
        {
            const double mx = .09 + idx * .088;
            const bool tick = std::sin(phase * 6.0 - idx * 2.1) > .3;
            hoop(pos(mx, .112, .026), f, y, .034, .009, Obsidian, 6, phase * .6);
            part(mx, .112, .026, {.038, .038, .016}, Chrome);
            part(mx, .112, .036, {.016, .016, .008}, tick ? Crimson : lamp);
        }
        // Visible mine puck advancing inside the glass-topped chute
        part(.22 + std::fmod(phase * .18, .16), 0, .006, {.054, .068, .018}, lamp);
        break;
    }
    case 8: // ping: parabolic acoustic sonar dish & concentric wave rings
    {
        gripX = .21;
        gripH = -.052;
        muzzleX = .20 + barrel * .84;
        // Central transducer stalk
        part(.22 + barrel * .26, 0, -.004, {barrel * .60, .054, .054}, Obsidian, tau / 8);
        // Stepped octagonal parabolic dish rings (kept below ADS line)
        ring(.22 + barrel * .46, 0, -.004, .042, .010, Obsidian, 8, phase * .5);
        ring(.22 + barrel * .58, 0, -.004, .056, .010, Chrome, 8, -phase * 1.4);
        ring(.22 + barrel * .70, 0, -.004, .066, .009, lamp, 10, phase * 2.1);
        // 3 tripod acoustic receiver prongs converging on central glowing transducer orb
        for (int idx = 0; idx < 3; ++idx)
        {
            const double ang = idx * (tau / 3.0) + tau / 6.0;
            const double l0 = std::cos(ang) * .064;
            const double h0 = -.004 + std::sin(ang) * .064;
            bar(.22 + barrel * .52, l0 * .78, -.004 + std::sin(ang) * .050, .22 + barrel * .70, l0, h0, .008,
                Obsidian);
            bar(.22 + barrel * .70, l0, h0, .22 + barrel * .84, 0, -.004, .006, Chrome);
        }
        const double orbSz = .028 + .006 * pulse;
        part(.22 + barrel * .84, 0, -.004, {orbSz, orbSz, orbSz}, s.kick > .4 ? Arc : lamp, phase * 2.5);
        break;
    }
    case 9: // chmod 000: cryo permission-lock emitter with twin frosted side tanks (Ice)
    {
        gripX = .23;
        gripH = -.052;
        muzzleX = .22 + barrel * .88;
        const double vib = s.kick * .006 * std::sin(phase * 48.0);
        // Central cryo core spire
        part(.22 + barrel * .38, 0, .002, {barrel * .82, .048, .048}, Chrome, tau / 8);
        part(.22 + barrel * .42, 0, .002, {barrel * .76, .024, .024}, lamp, tau / 8);
        // Twin pressurized frosted side tanks + coolant lines
        for (int side : {-1, 1})
        {
            part(.16, .086 * side, -.004, {.22, .046, .046}, Glass, tau / 8);
            part(.16, .086 * side, -.004, {.18, .028, .028}, lamp, tau / 8);
            part(.05, .086 * side, -.004, {.024, .054, .054}, Obsidian, tau / 8);
            part(.27, .086 * side, -.004, {.024, .054, .054}, Obsidian, tau / 8);
            bar(.27, .086 * side, -.004, .34, .030 * side, .002, .009, Chrome);
        }
        // 3 counter-rotating cryo focus rings
        for (int idx = 0; idx < 3; ++idx)
        {
            const double rx = .32 + idx * (barrel * .19);
            ring(rx, 0, .002, .040 - idx * .004, .007, idx % 2 == 0 ? lamp : Chrome, 8,
                 phase * (idx % 2 == 0 ? 2.8 : -3.2));
        }
        // Tri-pronged open cryogenic claw at muzzle
        for (int idx = 0; idx < 3; ++idx)
        {
            const double ang = idx * (tau / 3.0) - tau / 12.0;
            const double cl = std::cos(ang) * (.040 + vib);
            const double ch = .002 + std::sin(ang) * (.040 + vib);
            bar(.22 + barrel * .68, cl, ch, .22 + barrel * .90, cl * .62, .002 + std::sin(ang) * .025, .009,
                Obsidian);
            part(.22 + barrel * .88, cl * .62, .002 + std::sin(ang) * .025, {.018, .010, .010}, lamp);
        }
        break;
    }
    case 10: // pipe |: industrial ribbed conduit projector with twin vertical | electrode blades
    {
        gripX = .23;
        gripH = -.054;
        muzzleX = .22 + barrel * .86;
        // Thick central ribbed conduit pipe
        part(.22 + barrel * .40, 0, -.002, {barrel * .84, .076, .076}, Obsidian, tau / 8);
        for (int seg = 0; seg < 6; ++seg)
        {
            const double sx = .18 + seg * (barrel * .125);
            const bool arcLit = std::sin(phase * 14.0 - seg * 1.1) > .2;
            part(sx, 0, -.002, {.016, .092, .092}, arcLit ? lamp : Chrome, tau / 8);
        }
        // External side jumper bus-bars
        for (int side : {-1, 1})
        {
            bar(.08, .072 * side, .026, .22 + barrel * .74, .058 * side, .026, .010, Chrome);
            bar(.08, .072 * side, -.032, .22 + barrel * .74, .058 * side, -.032, .010, Obsidian);
            // Iconic vertical "|" twin cathode blades at muzzle (offset left/right to keep ADS clear)
            part(.22 + barrel * .82, .048 * side, .008, {.028, .014, .126}, Obsidian);
            part(.22 + barrel * .84, .048 * side, .008, {.012, .007, .114}, lamp);
        }
        // Crackling arc bridge across the lower electrode gap
        if (pulse > .35 || s.kick > .2)
            bar(.22 + barrel * .83, -.042, -.024 + .012 * std::sin(phase * 22.0), .22 + barrel * .83, .042,
                -.024 - .012 * std::sin(phase * 19.0), .005, Arc);
        break;
    }
    case 11: // /dev/null: open-frame singularity cage with floating void sphere & spinning gyros
    {
        gripX = .21;
        gripH = -.056;
        muzzleX = .22 + barrel * .76;
        const double coreX = .22 + barrel * .62;
        // Short collar mount
        part(.20, 0, -.004, {.12, .112, .112}, Obsidian, tau / 8);
        // 4 sweeping skeletal containment arms cradling the open void
        for (int idx = 0; idx < 4; ++idx)
        {
            const double ang = idx * (tau * .25) + tau / 8.0;
            const double al = std::cos(ang);
            const double ah = std::sin(ang);
            bar(.24, al * .054, -.004 + ah * .054, coreX, al * .076, -.004 + ah * .076, .011, Obsidian);
            bar(coreX, al * .076, -.004 + ah * .076, coreX + .11, al * .044, -.004 + ah * .044, .008, Chrome);
            part(coreX + .11, al * .044, -.004 + ah * .044, {.016, .012, .012}, lamp);
        }
        // Nested spinning gyroscopic gimbal rings
        hoop(pos(coreX, 0, -.004), y, z, .058, .006, Chrome, 12, phase * 2.4);
        hoop(pos(coreX, 0, -.004), f, z, .046, .005, lamp, 10, -phase * 3.5);
        // Floating pitch-black void singularity core
        const double voidSz = .044 + .007 * std::sin(phase * 4.5);
        part(coreX, 0, -.004, {voidSz, voidSz, voidSz}, Night, phase * 1.7);
        part(coreX, 0, -.004, {voidSz * .78, voidSz * .78, voidSz * .78}, Obsidian, -phase * 2.3);
        break;
    }
    case 12: // SIGHUP: broadcast signal disruptor with V-dipole antennas & helical glass tube (Rose)
    {
        gripX = .23;
        gripH = -.052;
        muzzleX = .22 + barrel * .84;
        const double tipFlex = s.kick * .018;
        // Central glass vacuum oscillator tube with helical Rose coil rings
        part(.22 + barrel * .38, 0, .002, {barrel * .80, .054, .054}, Glass, tau / 8);
        part(.22 + barrel * .38, 0, .002, {barrel * .76, .018, .018}, lamp, tau / 8);
        for (int idx = 0; idx < 5; ++idx)
        {
            const double hx = .20 + idx * (barrel * .145);
            ring(hx, 0, .002, .036, .006, idx % 2 == 0 ? lamp : Chrome, 6, phase * 4.2 + idx * .5);
        }
        // Wide V-shaped dipole broadcast antenna blades flaring outward (open center for ADS)
        for (int side : {-1, 1})
        {
            bar(.28, .044 * side, .016, .22 + barrel * .78, (.112 + tipFlex) * side, .062, .011, Obsidian);
            bar(.28, .044 * side, -.014, .22 + barrel * .78, (.112 + tipFlex) * side, -.054, .011, Obsidian);
            bar(.22 + barrel * .76, (.110 + tipFlex) * side, -.052, .22 + barrel * .76, (.110 + tipFlex) * side,
                .060, .006, lamp);
        }
        // Right-side boxy analog-cyber oscillator VU module
        part(.14, .086, -.006, {.132, .042, .068}, Obsidian);
        for (int idx = 0; idx < 4; ++idx)
        {
            const bool barOn = (idx + 1) * .24 < pulse + s.kick * .5;
            part(.095 + idx * .026, .109, -.006, {.014, .006, .014 + idx * .009}, barOn ? lamp : Night);
        }
        break;
    }
    default: // Terminal cannon (w == 0)
    {
        gripX = .25;
        gripH = -.052;
        muzzleX = .24 + barrel * .84;
        const double ventLift = s.kick * .010;
        // Sculpted ventilated upper barrel shroud
        part(.24 + barrel * .38, 0, .006, {barrel * .92, .088, .078}, Obsidian, tau / 8);
        part(.24 + barrel * .42, 0, .006, {barrel * .96, .052, .052}, Chrome, tau / 8);
        for (int side : {-1, 1})
        {
            part(.24 + barrel * .36, .052 * side, .026 + ventLift, {barrel * .76, .020, .024}, Obsidian);
            part(.24 + barrel * .36, .058 * side, .028 + ventLift, {barrel * .70, .007, .008}, lamp);
            for (int vent = 0; vent < 5; ++vent)
                part(.20 + vent * .062, .054 * side, -.004, {.024, .010, .028}, vent % 2 == 0 ? Night : Jade);
        }
        // Stepped diagonal muzzle compensator
        part(.24 + barrel * .84, 0, .006, {.068, .074, .070}, Chrome, tau / 8);
        part(.24 + barrel * .88, 0, .006, {.026, .056, .056}, Night, tau / 8);
        // Low-profile open holographic sight frame (clear center at h = .078)
        for (int side : {-1, 1})
            part(.05, .042 * side, .066, {.064, .009, .026}, Obsidian);
        part(.05, 0, .062, {.010, .074, .018}, Glass);
        // Under-barrel tactical laser/battery pack + angled foregrip
        part(.26, 0, -.048, {.22, .052, .034}, Night);
        part(.35, 0, -.048, {.014, .022, .016}, lamp);
        break;
    }
    }

    // Articulated dark armoured support glove and wrist (left hand cradling foregrip from lower-left)
    const double wx = gripX - .072;
    const double wl = -.086;
    const double wh = gripH - .054;
    // Segment the sleeve along the actual forearm axis so the plates stay attached at high pitch.
    const V wrist = pos(wx, wl, wh);
    const V elbow = pos(wx - .29, wl - .24, wh - .23);
    const V forearm = wrist - elbow;
    strut(elbow, wrist, .081, Night);
    strut(wrist, pos(gripX, -.047, gripH - .03), .055, Night);
    for (int cuff = 0; cuff < 9; ++cuff)
    {
        const V joint = elbow + forearm * (.11 * cuff);
        strut(joint, joint + forearm * .092, .107 - .002 * cuff, Obsidian);
        if (cuff == 7)
            strut(joint + forearm * .092, joint + forearm * .101, .091, Mint);
    }
    // Machined wrist hinge collar
    boxA(wx, wl, wh, {.034, .076, .066}, Chrome, .62, .42, .28);
    boxA(wx + .008, wl + .006, wh + .004, {.022, .080, .070}, Obsidian, .62, .42, .28);
    // Tactical palm + dorsal armour carapace + knuckle guard
    boxA(gripX - .006, -.044, gripH - .030, {.094, .064, .046}, Night, -.24, .18, .18);
    boxA(gripX - .014, -.068, gripH - .022, {.084, .022, .052}, Obsidian, -.24, .18, .22);
    boxA(gripX - .012, -.076, gripH - .016, {.066, .008, .008}, Mint, -.24, .18, .22);
    boxA(gripX + .026, -.060, gripH - .026, {.022, .032, .054}, Chrome, -.20, .14, .16);
    // Articulated thumb wrapping up the left rail (stays below ADS sightline)
    bar(gripX - .024, -.066, gripH - .010, gripX + .014, -.068, gripH + .018, .022, Obsidian);
    bar(gripX + .014, -.068, gripH + .018, gripX + .054, -.060, gripH + .024, .019, Night);
    part(gripX + .014, -.072, gripH + .018, {.014, .012, .014}, Chrome);
    // 4 articulated armoured fingers curling underneath and up the right side of the foregrip
    for (int fin = 0; fin < 4; ++fin)
    {
        const double fx = gripX + .034 - fin * .022;
        const double fThick = .0175 - fin * .0010;
        bar(fx, -.054, gripH - .040, fx + .006, .018, gripH - .046, fThick, Night);
        bar(fx + .006, .018, gripH - .046, fx + .010, .052, gripH - .016, fThick * .92, Obsidian);
        if (fin < 2)
            part(fx + .004, .018, gripH - .051, {.011, .014, .008}, Chrome);
    }

    // Muzzle discharge flash
    if (s.kick > .74)
    {
        const double flashSpin = phase * 31.0;
        part(muzzleX, 0, .002, {.15, .086, .086}, Arc, flashSpin);
        part(muzzleX + .04, 0, .002, {.09, .054, .054}, lamp, -flashSpin * .7);
    }
}
}
