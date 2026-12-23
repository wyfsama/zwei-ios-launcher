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
    double width_=800.0, height_=340.0;
    bool menu_=false;
    static constexpr double radius=.12, dead=.15;
    static constexpr unsigned buttonCount=static_cast<unsigned>(Action::Count);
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
    Rect buttonRegion(Action a) const {
        // Offsets from the bottom-right safe corner, in button diameters.
        static constexpr std::array<Vec,4> offsets{{{3.48,.57},{3.15,1.64},{1.98,2.44},{.68,2.48}}};
        double side=std::min({52.0, width_*.125, height_*.136});
        Vec offset=offsets[static_cast<unsigned>(a)];
        double cx=width_-side*offset.x;
        double cy=height_-side*offset.y;
        return {(cx-side/2)/width_,(cy-side/2)/height_,side/width_,side/height_};
    }
    bool hitsButton(Action action,Vec p) const {
        auto box=buttonRegion(action);
        double x=(p.x-box.x)/box.w-.5, y=(p.y-box.y)/box.h-.5;
        return x*x+y*y<=.25;
    }
    static Rect joystickRegion() { return stickRegion_; }
    double physicalRadius() const { return radius*std::min(width_,height_); }
    std::optional<Vec> activeCenter() const { return stickOwner_ ? std::optional<Vec>(center_) : std::nullopt; }
    bool canStartAt(Vec p) const {
        if (!valid(p)) return false;
        if (!menu_ && stickRegion_.contains(p)) return true;
        for(unsigned i=0;i<buttonCount;i++) if ((!menu_ || i==static_cast<unsigned>(Action::Menu)) && hitsButton(static_cast<Action>(i),p)) return true;
        return false;
    }
    bool begin(int id,Vec p) {
        if (!valid(p) || fingers_.count(id)) return false;
        if (!menu_ && !stickOwner_ && stickRegion_.contains(p)) {
            fingers_.emplace(id,Finger{std::nullopt,true}); stickOwner_=id; center_=p; stick_={}; return true;
        }
        for(unsigned i=0;i<buttonCount;i++) {
            Action a=static_cast<Action>(i);
            if ((!menu_ || a==Action::Menu) && hitsButton(static_cast<Action>(i),p)) {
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
