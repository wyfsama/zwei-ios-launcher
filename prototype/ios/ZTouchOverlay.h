// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Experimental native overlay; does not execute or inspect the original game.
@interface ZTouchOverlay : UIView
@property(nonatomic,copy,nullable) void (^onInput)(CGFloat stickX,CGFloat stickY,NSUInteger buttons);
- (void)cancelAllInputs;
- (void)setGameMenuMode:(BOOL)menu;
@end
NS_ASSUME_NONNULL_END
