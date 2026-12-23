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
        auto center=_model.activeCenter().value_or(zwei::Vec{.22,.7});
        CGPoint c=CGPointMake(_safeRect.origin.x+center.x*_safeRect.size.width,
                              _safeRect.origin.y+center.y*_safeRect.size.height);
        CGFloat r=_model.physicalRadius();
        [self drawArt:@"ZweiCompass" centeredAt:c inSize:CGSizeMake(2*r,2*r)];
        CGFloat x=c.x+state.stick.x*r*.58, y=c.y+state.stick.y*r*.58;
        UIBezierPath *gem=[UIBezierPath bezierPath];
        [gem moveToPoint:CGPointMake(x,y-r*.27)];
        [gem addLineToPoint:CGPointMake(x+r*.22,y)];
        [gem addLineToPoint:CGPointMake(x,y+r*.27)];
        [gem addLineToPoint:CGPointMake(x-r*.22,y)];
        [gem closePath];
        [[UIColor colorWithRed:.96 green:.75 blue:.36 alpha:1] setFill];
        [gem fill];
        [[UIColor colorWithRed:1 green:.96 blue:.73 alpha:1] setStroke];
        gem.lineWidth=2;
        [gem stroke];
    }
    NSArray<NSString *> *labels=@[@"主键",@"副键",@"辅助",@"开始"];
    NSArray<NSString *> *art=@[@"ZweiStar",@"ZweiLeaf",@"ZweiLeaf",@"ZweiLeaf"];
    for (NSUInteger i=0;i<labels.count;i++) {
        auto action=static_cast<zwei::Action>(i);
        if (_menu && action!=zwei::Action::Menu) continue;
        CGRect box=[self rectFor:_model.buttonRegion(action)];
        CGPoint c=CGPointMake(CGRectGetMidX(box),CGRectGetMidY(box));
        CGFloat scale=state.down(action)?.76:.86;
        CGSize size=CGSizeMake(box.size.width*scale,box.size.height*scale);
        CGRect badge=CGRectMake(c.x-size.width/2,c.y-size.height*.45,size.width,size.height*.90);
        [[UIImage imageNamed:art[i]] drawInRect:badge];
        BOOL primary=action==zwei::Action::Attack;
        if (primary) c.y-=MIN(size.width,size.height)*.07;
        if (!primary) c.x+=size.width*.05;
        UIColor *ink=primary?[UIColor colorWithRed:.20 green:.12 blue:.18 alpha:1]:UIColor.whiteColor;
        NSDictionary *attrs=@{NSFontAttributeName:[UIFont boldSystemFontOfSize:MIN(14,size.width*.28)],
                              NSForegroundColorAttributeName:ink};
        CGSize text=[labels[i] sizeWithAttributes:attrs];
        [labels[i] drawAtPoint:CGPointMake(c.x-text.width/2,c.y-text.height/2) withAttributes:attrs];
    }
}
@end
