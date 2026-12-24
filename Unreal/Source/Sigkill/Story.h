#pragma once
#include <string>
#include <vector>
namespace sk
{
using Str = std::string;
template <class T> using List = std::vector<T>;
using Names = List<Str>;
struct Objective
{
    Str id, kind, text, hint, at, log, weapon, prop;
    Names waves, arms, gives, unlocks;
    int count;
    double seconds, radius;
};
struct Log
{
    Str id, name, at, text;
};
struct Line
{
    Str event, speaker, text;
    double wait;
};
struct Transition
{
    Str event, target;
    double seconds;
};
struct Wave
{
    Str id, kind, event, after, wake, withdraw, seal, tag;
    Names points;
    int count, left, elites;
    double health, cap, interval, delay;
};
struct District
{
    Str id, name;
    int seed, towers, giants, cables;
    Names words, folders;
};
struct Mission
{
    Str id, title, goal, style;
    Names loadout, abilities;
    List<Objective> goals;
    List<Log> logs;
    List<Line> lines;
    List<Transition> shifts;
    List<Wave> waves;
    District city;
    double hold;
};
struct Weapon
{
    Str id, name;
    double interval, range, damage;
    int pellets;
    double spread;
    int size, reserve;
    double reload;
};
const List<Weapon>& arsenal();
const List<Mission>& story();
const Names& credits();
}
