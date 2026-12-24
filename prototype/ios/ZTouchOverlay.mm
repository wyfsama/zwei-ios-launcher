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
    UIView *_itemPanel;
    UIStackView *_itemButtons;
    UILabel *_itemCaption;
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
        [self setupItemPanel];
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
    [self layoutItemPanel];
    [self setNeedsDisplay];
}
- (CGRect)itemBarRect {
    auto box=zwei::itemBarRegion(self.bounds.size.width,self.bounds.size.height);
    return CGRectMake(self.bounds.origin.x+box.x,self.bounds.origin.y+box.y,box.w,box.h);
}
- (void)setupItemPanel {
    _itemPanel=[[UIView alloc] initWithFrame:CGRectZero];
    _itemPanel.hidden=YES;
    _itemPanel.backgroundColor=[UIColor colorWithRed:.08 green:.10 blue:.13 alpha:.92];
    _itemPanel.layer.cornerRadius=10;
    _itemPanel.layer.borderWidth=1;
    _itemPanel.layer.borderColor=[UIColor colorWithRed:1 green:.90 blue:.65 alpha:.9].CGColor;
    [self addSubview:_itemPanel];
    _itemCaption=[[UILabel alloc] initWithFrame:CGRectZero];
    _itemCaption.text=@"原版光标 · 确认选中的物品";
    _itemCaption.textColor=[UIColor colorWithRed:1 green:.90 blue:.65 alpha:1];
    _itemCaption.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    _itemCaption.textAlignment=NSTextAlignmentCenter;
    [_itemPanel addSubview:_itemCaption];
    _itemButtons=[[UIStackView alloc] initWithFrame:CGRectZero];
    _itemButtons.axis=UILayoutConstraintAxisHorizontal;
    _itemButtons.distribution=UIStackViewDistributionFillEqually;
    _itemButtons.spacing=4;
    NSArray<NSString *> *labels=@[@"◀",@"▶",@"使用",@"移动",@"关闭"];
    for (NSUInteger i=0;i<labels.count;++i) {
        UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
        button.tag=static_cast<NSInteger>(i);
        [button setTitle:labels[i] forState:UIControlStateNormal];
        [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        button.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        button.backgroundColor=[UIColor colorWithWhite:1 alpha:.12];
        button.layer.cornerRadius=7;
        [button addTarget:self action:@selector(itemButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        [_itemButtons addArrangedSubview:button];
    }
    _itemButtons.arrangedSubviews[0].accessibilityLabel=@"选择上一个物品";
    _itemButtons.arrangedSubviews[1].accessibilityLabel=@"选择下一个物品";
    [_itemPanel addSubview:_itemButtons];
}
- (void)layoutItemPanel {
    CGRect bar=[self itemBarRect];
    CGFloat width=MIN(CGRectGetWidth(_safeRect),300.0);
    CGFloat height=72;
    CGFloat x=MAX(CGRectGetMinX(_safeRect),MIN(CGRectGetMaxX(bar),CGRectGetMaxX(_safeRect))-width);
    CGFloat y=MAX(CGRectGetMinY(_safeRect),CGRectGetMinY(bar)-height-6);
    _itemPanel.frame=CGRectMake(x,y,width,height);
    _itemCaption.frame=CGRectMake(4,3,MAX(0,width-8),20);
    _itemButtons.frame=CGRectMake(4,25,MAX(0,width-8),42);
}
- (void)itemButtonPressed:(UIButton *)button {
    if (_itemPanel.hidden || self.hidden || _menu) return;
    if (button.tag==4) { _itemPanel.hidden=YES; return; }
    if (button.tag>=0 && button.tag<=3 && self.onItemCommand)
        self.onItemCommand(static_cast<ZItemCommand>(button.tag));
    if (button.tag==ZItemUse || button.tag==ZItemMove) _itemPanel.hidden=YES;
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
    if (!_itemPanel.hidden && CGRectContainsPoint(_itemPanel.frame,p)) return YES;
    if (!_menu && CGRectContainsPoint([self itemBarRect],p)) return YES;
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
        if (!_menu && CGRectContainsPoint([self itemBarRect],point)) {
            if (!_itemTouch) { _itemTouch=key; _itemStart=point; _itemDraggedVertically=NO; }
            continue;
        }
        // Do not keep item actions visible while normal gameplay input begins.
        _itemPanel.hidden=YES;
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
            const auto gesture=zwei::classifyItemGesture({_itemStart.x,_itemStart.y},{point.x,point.y},CGRectGetWidth([self itemBarRect])/12);
            if (gesture==zwei::ItemGesture::ShowMenu) {
                [self layoutItemPanel];
                _itemPanel.hidden=NO;
            } else if (self.onItemCommand && (gesture==zwei::ItemGesture::Previous || gesture==zwei::ItemGesture::Next)) {
                self.onItemCommand(gesture==zwei::ItemGesture::Previous ? ZItemPrevious : ZItemNext);
            }
        }
    }
    [self releaseTouches:touches];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { (void)event; [self releaseTouches:touches]; }
- (void)cancelAllInputs { _model.releaseAll(); [_ids removeAllObjects]; _itemTouch=nil; _itemPanel.hidden=YES; [self emitInput]; }
- (void)setGameMenuMode:(BOOL)menu {
    if (_menu!=menu) { _menu=menu; _model.setMenuMode(menu); [_ids removeAllObjects]; _itemTouch=nil; _itemPanel.hidden=YES; [self emitInput]; }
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
