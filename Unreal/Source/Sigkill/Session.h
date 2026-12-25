#pragma once
#include "Story.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <set>
#include <map>

namespace sk
{
// Metres, Unreal axes. Angles in radians throughout simulation and scene construction.
constexpr double tau = 6.283185307179586;
struct V
{
    double x = 0, y = 0, z = 0;
    V operator+(V b) const { return {x + b.x, y + b.y, z + b.z}; }
    V operator-(V b) const { return {x - b.x, y - b.y, z - b.z}; }
    V operator*(double k) const { return {x * k, y * k, z * k}; }
    double dot(V b) const { return x * b.x + y * b.y + z * b.z; }
    double len() const { return std::sqrt(dot(*this)); }
    V unit() const { return *this * (1 / std::max(.00001, len())); }
    V flat() const { return {x, y, 0}; }
};
inline V dir(double a, double b = 0)
{
    return {cos(a) * cos(b), sin(a) * cos(b), sin(b)};
}
struct Input
{
    double forward = 0, right = 0, dx = 0, dy = 0;
    int slot = -1;
    bool jump = false, slide = false, crouch = false, aim = false, fire = false, reload = false;
    bool stop = false, root = false, vision = false, breaker = false, cycle = false, audit = false;
};
struct LookSettings
{
    int mousePercent = 100;
    bool invertY = false;

    void setSensitivity(int percent) { mousePercent = std::clamp(percent, 10, 300); }
    void apply(Input& in, double mx, double my, double rx, double ry, double dt) const
    {
        const double scale = .0022 * (mousePercent / 100.);
        in.dx = mx * scale + rx * dt * 2.62;
        in.dy = -my * scale + ry * dt * 2.62;
        if (invertY)
            in.dy = -in.dy;
    }
};
struct QualityPreview
{
    enum class Action { None, Preview, Revert, Keep };
    static constexpr int maxQuality = 3; // Epic. Cinematic can exhaust Vulkan memory in one frame.
    int target = -1;
    double deadline = 0;

    bool active() const { return target >= 0; }
    int secondsLeft(double now) const { return active() ? int(std::ceil(std::max(0., deadline - now))) : 0; }
    Action update(int saved, int change, bool accept, bool cancel, double now)
    {
        if (active() && (cancel || now >= deadline || accept))
        {
            target = -1;
            return cancel || now >= deadline ? Action::Revert : Action::Keep;
        }
        if (!change || cancel || accept)
            return Action::None;
        const int current = active() ? target : saved;
        const int next = current < 0 ? 2 : std::clamp(current + change, 0, maxQuality);
        if (next == current)
            return Action::None;
        if (next == saved)
        {
            target = -1;
            return Action::Revert;
        }
        target = next;
        deadline = now + 12.;
        return Action::Preview;
    }
};
struct Foe
{
    const Wave* wave;
    V pos;
    int serial;
    double hp, rad, attack = 1, frozen = 0, confused = 0;
    bool asleep = false, marked = false;
    int adapted = -1;
    int parent = 0, seals = 2;
    double tell = 0, reel = 0, mend = 0, flash = 0, fuse = 0;
    V push{};
    int pid() const { return kind() == "shell" ? 6666 : kind() == "parent" ? 4087 : 10000 + serial; }
    const Str& kind() const { return wave->kind; }
};
struct Spawner
{
    const Wave* wave;
    double due;
    int sent = 0;
};
struct Notice
{
    double due;
    Str by, text;
};
struct Effect
{
    V a, b;
    Str type;
    double left, duration;
};
struct Device
{
    V pos;
    int slot;
    double fuse;
    int depth = 0;
    V motion{};
    double flight = 0;
};
struct Crate
{
    V pos, half;
};
struct Pickup
{
    V pos;
    int slot;
};
struct Gun
{
    int ammo = 0, extra = 0;
    double next = 0;
    bool owned = false;
};
struct Session
{
    int level = 0, step = 0, kills = 0, charge = 0, rail = 0, weapon = 0, previous = 0, hits = 0;
    int progress = 0, breaker = 0, serial = 0;
    std::array<int, 4> programs{1, 1, 1, 1};
    List<Pickup> pickups;
    bool audit = false;
    double exploit = 0, nextUse = 0, nextDrop = 15, blackout = 0;
    V ghostVelocity{};
    int dropIndex = 0, arenaRound = 1;
    double nextRound = 90, iceDue = 0;
    bool dead = false, won = false, arena = false, slow = false, scan = false, dark = false, jammed = false;
    double clock = 0, elapsed = 0, age = 0, health = 100, yaw = 0, pitch = 0, lift = 1.65, ads = 0, slide = 0;
    double root = 0, energy = 1, sight = 1, ping = 0, cool = 0, reload = 0, hurt = 0, kick = 0, confirm = 0;
    double cloak = 0, decoy = 0, nextJob = 0, nextFork = 0, reading = 0, transition = 0, shiftLeft = 0;
    Str style, terminal, caption, who;
    V player = {-24, 0, 0}, velocity, ghost;
    std::array<Gun, 13> guns{};
    std::set<Str> events, skills, read;
    std::map<Str, int> reaped;
    List<Spawner> spawners;
    List<Foe> enemies;
    List<Crate> cover;
    List<Notice> queue;
    List<Effect> effects;
    List<Device> devices;
    void begin(int index, bool freePlay = false);
    void tick(double dt, const Input& input);
    const Mission& mission() const { return story()[level]; }
    bool canExit() const { return won && elapsed >= mission().hold && queue.empty() && cool <= 0; }
    const Objective& goal() const { return mission().goals[step]; }
    V eye() const { return player + V{0, 0, lift}; }
    V point(const Str& id) const;
    V destination() const;
    double floor(double x) const;
    double trace(V p, V aim, double limit) const;
    bool relevant(const Foe& e) const;
    void addFx(V a, V b, Str name, double duration) { effects.push_back({a, b, name, duration, duration}); }
    void event(const Str& id);
    void give(const Names& ids);
    void enter();
    void spawn(const Wave& w, int n);
    void link(Foe& child);
    void sever(const Foe& parent);
    void runBreaker();
    void waves();
    void move(double dt, const Input& input);
    void combat(double dt, const Input& input);
    void damage(Foe& e, double amount, int source);
    void attack(double dt);
    void advance();
    void fail();
};
}
