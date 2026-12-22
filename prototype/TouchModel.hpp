// SPDX-License-Identifier: GPL-2.0-or-later
// Engine-independent interaction experiment. Coordinates are normalized to the safe area.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <optional>
#include <unordered_map>
namespace zwei {
struct Vec { double x=0, y=0; };
enum class Action { Attack, Skill, SwitchCharacter, Menu, Count };
struct Rect { double x,y,w,h; bool contains(Vec p) const {
    return p.x>=x && p.x<=x+w && p.y>=y && p.y<=y+h;
}};
struct Output {
    Vec stick{};
    std::array<bool,static_cast<unsigned>(Action::Count)> pressed{};
    bool down(Action a) const { return pressed[static_cast<unsigned>(a)]; }
};
class TouchModel {
    struct Finger { std::optional<Action> action; bool stick=false; };
    std::unordered_map<int,Finger> fingers_;
    std::optional<int> stickOwner_;
    Vec center_{}, stick_{};
    double width_=1.0, height_=1.0;
    bool menu_=false;
    static constexpr double radius=.12, dead=.15;
    static constexpr std::array<Rect,4> regions_{{{.82,.58,.14,.24},{.65,.43,.14,.20},{.66,.72,.14,.19},{.84,.06,.12,.19}}};
    static constexpr Rect stickRegion_{.02,.37,.45,.60};
    static bool valid(Vec p) { return std::isfinite(p.x) && std::isfinite(p.y); }
    void calc(Vec p) {
        const double x=(p.x-center_.x)*width_, y=(p.y-center_.y)*height_, d=std::hypot(x,y);
        const double physicalRadius=radius*std::min(width_,height_);
        if (!std::isfinite(d) || d <= physicalRadius*dead) { stick_={}; return; }
        double mag=std::clamp((d/physicalRadius-dead)/(1-dead),0.0,1.0);
        stick_={x/d*mag,y/d*mag};
    }
public:
    // Reconfigure only on a real layout change so ongoing input is never silently remapped.
    void resize(double width,double height) {
        if (!std::isfinite(width) || !std::isfinite(height) || width<=0 || height<=0) return;
        if(width!=width_ || height!=height_) { releaseAll(); width_=width; height_=height; }
    }
    static Rect buttonRegion(Action a) { return regions_[static_cast<unsigned>(a)]; }
    static Rect joystickRegion() { return stickRegion_; }
    double physicalRadius() const { return radius*std::min(width_,height_); }
    std::optional<Vec> activeCenter() const { return stickOwner_ ? std::optional<Vec>(center_) : std::nullopt; }
    bool canStartAt(Vec p) const {
        if (!valid(p)) return false;
        if (!menu_ && stickRegion_.contains(p)) return true;
        for(unsigned i=0;i<regions_.size();i++) if ((!menu_ || i==static_cast<unsigned>(Action::Menu)) && regions_[i].contains(p)) return true;
        return false;
    }
    bool begin(int id,Vec p) {
        if (!valid(p) || fingers_.count(id)) return false;
        if (!menu_ && !stickOwner_ && stickRegion_.contains(p)) {
            fingers_.emplace(id,Finger{std::nullopt,true}); stickOwner_=id; center_=p; stick_={}; return true;
        }
        for(unsigned i=0;i<regions_.size();i++) {
            Action a=static_cast<Action>(i);
            if ((!menu_ || a==Action::Menu) && regions_[i].contains(p)) {
                fingers_.emplace(id,Finger{a,false}); return true;
            }
        }
        return false;
    }
    void move(int id,Vec p) {
        if (stickOwner_ == id && valid(p)) calc(p);
    }
    void end(int id) {
        fingers_.erase(id);
        if (stickOwner_==id) { stickOwner_.reset(); stick_={}; }
    }
    void cancel(int id) { end(id); }
    void releaseAll() { fingers_.clear(); stickOwner_.reset(); stick_={}; }
    // State must be supplied by a trusted future adapter; this does not detect PSP menus.
    void setMenuMode(bool value) { if (value!=menu_) { releaseAll(); menu_=value; } }
    Output output() const {
        Output state; state.stick=stick_;
        for(const auto &[id,f]:fingers_) if(f.action) state.pressed[static_cast<unsigned>(*f.action)]=true;
        return state;
    }
};
}
