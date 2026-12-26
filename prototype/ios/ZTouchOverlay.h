// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Commands operate on the game's current visible cursor, not an inferred item index.
typedef NS_ENUM(NSUInteger, ZItemCommand) { ZItemPrevious, ZItemNext, ZItemUse, ZItemMove };
// Experimental native overlay; does not execute or inspect the original game.
@interface ZTouchOverlay : UIView
@property(nonatomic,copy,nullable) void (^onInput)(CGFloat stickX,CGFloat stickY,NSUInteger buttons);
@property(nonatomic,copy,nullable) void (^onItemCommand)(ZItemCommand command);
- (void)cancelAllInputs;
- (void)setGameMenuMode:(BOOL)menu;
@end
NS_ASSUME_NONNULL_END
