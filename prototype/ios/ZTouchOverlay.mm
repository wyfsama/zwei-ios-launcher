// SPDX-License-Identifier: GPL-2.0-or-later
#import "ZTouchOverlay.h"
#include "../TouchModel.hpp"
#include <cstdint>
@implementation ZTouchOverlay {
    zwei::TouchModel _model;
    NSMutableDictionary<NSValue *,NSNumber *> *_ids;
    NSUInteger _nextID;
    CGRect _safeRect;
    BOOL _menu;
    BOOL _upper;
    zwei::InventoryTarget _target;
    NSValue *_itemTouch;
    CGPoint _itemStart;
    BOOL _itemDraggedVertically;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.backgroundColor=UIColor.clearColor;
        self.opaque=NO;
        self.multipleTouchEnabled=YES;
        _ids=[NSMutableDictionary dictionary];
        _nextID=1;
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applicationWillResign:) name:UIApplicationWillResignActiveNotification object:nil];
    }
    return self;
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)applicationWillResign:(NSNotification *)note { (void)note; [self cancelAllInputs]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect next=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);
    if (!CGRectEqualToRect(_safeRect,next)) {
        [self cancelAllInputs];
        _safeRect=next;
        _model.resize(next.size.width,next.size.height);
    }
    [self setNeedsDisplay];
}
- (std::optional<zwei::InventoryTarget>)targetAt:(CGPoint)p upper:(BOOL)upper {
    CGRect b=self.bounds;
    CGFloat w=MIN(b.size.width,b.size.height*480/272);
    CGFloat h=w*272/480;
    return zwei::inventoryTarget({CGRectGetMidX(b)-w/2,CGRectGetMidY(b)-h/2,w,h},{p.x,p.y},upper);
}
- (zwei::Vec)normalized:(CGPoint)p {
    if (_safeRect.size.width<=0 || _safeRect.size.height<=0) return {-1,-1};
    return {(p.x-_safeRect.origin.x)/_safeRect.size.width,(p.y-_safeRect.origin.y)/_safeRect.size.height};
}
- (CGRect)rectFor:(zwei::Rect)box {
    return CGRectMake(_safeRect.origin.x+box.x*_safeRect.size.width,_safeRect.origin.y+box.y*_safeRect.size.height,box.w*_safeRect.size.width,box.h*_safeRect.size.height);
}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {
    (void)event;
    if (!_menu && ([self targetAt:p upper:YES] || [self targetAt:p upper:NO])) return YES;
    return CGRectContainsPoint(_safeRect,p) && _model.canStartAt([self normalized:p]);
}
- (void)emitInput {
    const auto state=_model.output();
    NSUInteger mask=0;
    for(NSUInteger i=0;i<state.pressed.size();++i) if(state.pressed[i]) mask|=(NSUInteger(1)<<i);
    if (self.onInput) self.onInput(state.stick.x,state.stick.y,mask);
    [self setNeedsDisplay];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches) {
        NSValue *key=[NSValue valueWithNonretainedObject:touch];
        if (_ids[key] || [_itemTouch isEqual:key]) continue;
        CGPoint point=[touch locationInView:self];
        auto upper=[self targetAt:point upper:YES];
        auto target=upper ? upper : [self targetAt:point upper:NO];
        if (!_menu && target) {
            if (!_itemTouch) {
                _itemTouch=key; _itemStart=point; _itemDraggedVertically=NO;
                _target=*target; _upper=upper.has_value();
            }
            continue;
        }
        if (self.onInventoryCancel) self.onInventoryCancel();
        int identifier=static_cast<int>(_nextID++);
        if (_model.begin(identifier,[self normalized:[touch locationInView:self]])) _ids[key]=@(identifier);
    }
    [self emitInput];
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches) {
        NSValue *key=[NSValue valueWithNonretainedObject:touch];
        if ([_itemTouch isEqual:key]) {
            CGPoint point=[touch locationInView:self];
            if (std::abs(point.y-_itemStart.y)>24) _itemDraggedVertically=YES;
            continue;
        }
        NSNumber *identifier=_ids[key];
        if(identifier) _model.move(identifier.intValue,[self normalized:[touch locationInView:self]]);
    }
    [self emitInput];
}
- (void)releaseTouches:(NSSet<UITouch *> *)touches {
    for(UITouch *touch in touches) {
        NSValue *key=[NSValue valueWithNonretainedObject:touch];
        if ([_itemTouch isEqual:key]) { _itemTouch=nil; continue; }
        NSNumber *identifier=_ids[key];
        if(identifier) { _model.end(identifier.intValue); [_ids removeObjectForKey:key]; }
    }
    [self emitInput];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for (UITouch *touch in touches) {
        if (!_menu && !_itemDraggedVertically && [_itemTouch isEqual:[NSValue valueWithNonretainedObject:touch]]) {
            CGPoint point=[touch locationInView:self];
            auto target=[self targetAt:point upper:_upper];
            if (target && target->row==_target.row && target->index==_target.index && self.onInventoryTap)
                self.onInventoryTap(_upper,target->row==zwei::InventoryRow::Tabs,target->index);
        }
    }
    [self releaseTouches:touches];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event; [self releaseTouches:touches]; }
- (void)cancelAllInputs { _model.releaseAll(); [_ids removeAllObjects]; _itemTouch=nil; if (self.onInventoryCancel) self.onInventoryCancel(); [self emitInput]; }
- (void)setGameMenuMode:(BOOL)menu {
    if (_menu!=menu) { _menu=menu; _model.setMenuMode(menu); [_ids removeAllObjects]; _itemTouch=nil; if (self.onInventoryCancel) self.onInventoryCancel(); [self emitInput]; }
}
- (void)drawArt:(NSString *)name centeredAt:(CGPoint)c inSize:(CGSize)size {
    UIImage *image=[UIImage imageNamed:name];
    if (!image) return;
    CGFloat scale=MIN(size.width/image.size.width,size.height/image.size.height);
    CGFloat w=image.size.width*scale, h=image.size.height*scale;
    [image drawInRect:CGRectMake(c.x-w/2,c.y-h/2,w,h)];
}

- (void)drawRect:(CGRect)rect {
    (void)rect;
    if (CGRectIsEmpty(_safeRect)) return;
    auto state=_model.output();
    if (!_menu) {
        CGFloat r=_model.physicalRadius();
        auto center=_model.activeCenter().value_or(zwei::Vec{.085,.78});
        CGFloat x=std::clamp<CGFloat>(center.x*_safeRect.size.width,r,_safeRect.size.width-r);
        CGFloat y=std::clamp<CGFloat>(center.y*_safeRect.size.height,r,_safeRect.size.height-r);
        CGPoint c=CGPointMake(CGRectGetMinX(_safeRect)+x,CGRectGetMinY(_safeRect)+y);
        UIBezierPath *base=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x-r,c.y-r,2*r,2*r)];
        [[UIColor colorWithRed:.04 green:.12 blue:.16 alpha:.48] setFill];
        [base fill];
        [[UIColor colorWithRed:1 green:.90 blue:.65 alpha:.92] setStroke];
        base.lineWidth=2;
        [base stroke];
        CGPoint knob=CGPointMake(c.x+state.stick.x*r*.58,c.y+state.stick.y*r*.58);
        [self drawArt:@"ZweiSwallow" centeredAt:knob inSize:CGSizeMake(r*.82,r*.82)];
    }
    NSArray<NSString *> *art=@[@"ZweiSword",@"ZweiSpark",@"ZweiSwap",@"ZweiBag"];
    for (NSUInteger i=0;i<art.count;i++) {
        auto action=static_cast<zwei::Action>(i);
        if (_menu && action!=zwei::Action::Menu) continue;
        CGRect box=[self rectFor:_model.buttonRegion(action)];
        CGFloat diameter=box.size.width*(state.down(action)?.80:.91);
        CGPoint center=CGPointMake(CGRectGetMidX(box),CGRectGetMidY(box));
        [self drawArt:art[i] centeredAt:center inSize:CGSizeMake(diameter,diameter)];
    }
}
@end
