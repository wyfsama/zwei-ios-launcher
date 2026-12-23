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
- (zwei::Vec)normalized:(CGPoint)p {
    if (_safeRect.size.width<=0 || _safeRect.size.height<=0) return {-1,-1};
    return {(p.x-_safeRect.origin.x)/_safeRect.size.width,(p.y-_safeRect.origin.y)/_safeRect.size.height};
}
- (CGRect)rectFor:(zwei::Rect)box {
    return CGRectMake(_safeRect.origin.x+box.x*_safeRect.size.width,_safeRect.origin.y+box.y*_safeRect.size.height,box.w*_safeRect.size.width,box.h*_safeRect.size.height);
}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {
    (void)event;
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
        if (_ids[key]) continue;
        int identifier=static_cast<int>(_nextID++);
        if (_model.begin(identifier,[self normalized:[touch locationInView:self]])) _ids[key]=@(identifier);
    }
    [self emitInput];
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    (void)event;
    for(UITouch *touch in touches) {
        NSNumber *identifier=_ids[[NSValue valueWithNonretainedObject:touch]];
        if(identifier) _model.move(identifier.intValue,[self normalized:[touch locationInView:self]]);
    }
    [self emitInput];
}
- (void)releaseTouches:(NSSet<UITouch *> *)touches {
    for(UITouch *touch in touches) {
        NSValue *key=[NSValue valueWithNonretainedObject:touch];
        NSNumber *identifier=_ids[key];
        if(identifier) { _model.end(identifier.intValue); [_ids removeObjectForKey:key]; }
    }
    [self emitInput];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event; [self releaseTouches:touches]; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event; [self releaseTouches:touches]; }
- (void)cancelAllInputs { _model.releaseAll(); [_ids removeAllObjects]; [self emitInput]; }
- (void)setGameMenuMode:(BOOL)menu {
    if (_menu!=menu) { _menu=menu; _model.setMenuMode(menu); [_ids removeAllObjects]; [self emitInput]; }
}
- (void)drawDial:(CGPoint)center radius:(CGFloat)radius accent:(UIColor *)accent pressed:(BOOL)pressed {
    CGRect bounds=CGRectMake(center.x-radius,center.y-radius,radius*2,radius*2);
    UIBezierPath *disc=[UIBezierPath bezierPathWithOvalInRect:bounds];
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx,CGSizeMake(0,2),3,[UIColor colorWithWhite:0 alpha:.85].CGColor);
    [[UIColor colorWithRed:.055 green:.10 blue:.15 alpha:.86] setFill];
    [disc fill];
    CGContextRestoreGState(ctx);
    [accent setStroke];
    disc.lineWidth=pressed?3:2;
    [disc stroke];
    UIBezierPath *inner=[UIBezierPath bezierPathWithOvalInRect:CGRectInset(bounds,4,4)];
    [[accent colorWithAlphaComponent:pressed?.53:.15] setFill];
    [inner fill];
    [[accent colorWithAlphaComponent:.58] setStroke];
    inner.lineWidth=.8;
    [inner stroke];
}

- (void)drawRect:(CGRect)rect {
    (void)rect;
    if (CGRectIsEmpty(_safeRect)) return;
    UIColor *gold=[UIColor colorWithRed:1 green:.84 blue:.50 alpha:1];
    UIColor *jade=[UIColor colorWithRed:.54 green:.91 blue:.86 alpha:1];
    auto state=_model.output();
    if (!_menu) {
        auto active=_model.activeCenter();
        auto center=active.value_or(zwei::Vec{.22,.7});
        CGPoint c=CGPointMake(_safeRect.origin.x+center.x*_safeRect.size.width,
                              _safeRect.origin.y+center.y*_safeRect.size.height);
        CGFloat r=_model.physicalRadius();
        [self drawDial:c radius:r accent:jade pressed:NO];
        // Four inset chevrons remain legible on both light and dark scenery.
        CGContextRef ctx=UIGraphicsGetCurrentContext();
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx,c.x,c.y);
        [jade setFill];
        for (int i=0;i<4;i++) {
            UIBezierPath *p=[UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(0,-r*.82)];
            [p addLineToPoint:CGPointMake(r*.10,-r*.66)];
            [p addLineToPoint:CGPointMake(-r*.10,-r*.66)];
            [p closePath];
            [p fill];
            CGContextRotateCTM(ctx,static_cast<CGFloat>(std::acos(-1.0)/2));
        }
        CGContextRestoreGState(ctx);
        CGFloat thumb=r*.41;
        CGPoint knob=CGPointMake(c.x+state.stick.x*(r-thumb),c.y+state.stick.y*(r-thumb));
        [self drawDial:knob radius:thumb accent:active?gold:jade pressed:active.has_value()];
    }
    NSArray<NSString *> *labels=@[@"主键",@"副键",@"辅助",@"开始"];
    for (NSUInteger i=0;i<labels.count;i++) {
        auto action=static_cast<zwei::Action>(i);
        if (_menu && action!=zwei::Action::Menu) continue;
        CGRect box=[self rectFor:zwei::TouchModel::buttonRegion(action)];
        CGPoint c=CGPointMake(CGRectGetMidX(box),CGRectGetMidY(box));
        BOOL primary=action==zwei::Action::Attack;
        BOOL pressed=state.down(action);
        CGFloat r=MIN(box.size.width,box.size.height)*(primary?.47:.42);
        if (pressed) r*=.94;
        [self drawDial:c radius:r accent:primary?gold:jade pressed:pressed];
        NSDictionary *attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:MIN(19,r*.57) weight:UIFontWeightBold],
                              NSForegroundColorAttributeName:UIColor.whiteColor};
        CGSize size=[labels[i] sizeWithAttributes:attrs];
        [labels[i] drawAtPoint:CGPointMake(c.x-size.width/2,c.y-size.height/2) withAttributes:attrs];
    }
}
@end
