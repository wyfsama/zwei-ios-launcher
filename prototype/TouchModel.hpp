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
// Experimental HUD hit region in the fitted PSP viewport, not in safe-area units.
// No inference about the game's current selected slot or menu state.
inline Rect itemBarRegion(double width,double height) {
    if (!std::isfinite(width) || !std::isfinite(height) || width<=0 || height<=0)
        return {0,0,0,0};
    constexpr double aspect=480.0/272.0;
    const double w=std::min(width,height*aspect), h=w/aspect;
    return {(width-w)/2+w*.555,(height-h)/2+h*.92,w*.435,h*.08};
}
// Coordinates measured in the 480x272 PSP image. The caller supplies the
// displayed viewport and distinguishes the open inventory from the field HUD.
enum class InventoryRow { Tabs, Slots };
struct InventoryTarget { InventoryRow row; int index; };
inline std::optional<InventoryTarget> inventoryTarget(Rect viewport, Vec touch, bool inventoryOpen) {
    if (viewport.w<=0 || viewport.h<=0 || !viewport.contains(touch)) return {};
    double x=(touch.x-viewport.x)*480/viewport.w;
    double y=(touch.y-viewport.y)*272/viewport.h;
    if (inventoryOpen && y>=78 && y<90 && x>=172 && x<264) {
        // Visible tab widths vary with the active page. Only accept their distinct centers.
        constexpr double centers[]={187,207,225,247};
        for (int i=0;i<4;i++) if (std::abs(x-centers[i])<=6) return InventoryTarget{InventoryRow::Tabs,i};
    }
    double top=inventoryOpen?69:252;
    if (y>=top && y<top+17 && x>=280 && x<472)
        return InventoryTarget{InventoryRow::Slots,static_cast<int>((x-280)/16)};
    return {};
}
enum class ItemGesture { None, ShowMenu, Previous, Next };
inline ItemGesture classifyItemGesture(Vec start,Vec end,double slotWidth) {
    if (!std::isfinite(start.x) || !std::isfinite(start.y) ||
        !std::isfinite(end.x) || !std::isfinite(end.y) ||
        !std::isfinite(slotWidth) || slotWidth<=0) return ItemGesture::None;
    const double dx=end.x-start.x, dy=end.y-start.y;
    // A deliberate swipe changes one slot; a tap only reveals controls.
    const double threshold=std::max(12.0,slotWidth*.65);
    if (std::abs(dx)>=threshold && std::abs(dx)>std::abs(dy)*1.5)
        return dx<0 ? ItemGesture::Previous : ItemGesture::Next;
    if (std::hypot(dx,dy)<threshold*.55) return ItemGesture::ShowMenu;
    return ItemGesture::None;
}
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
