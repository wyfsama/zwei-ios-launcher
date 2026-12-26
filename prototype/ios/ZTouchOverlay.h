// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface ZTouchOverlay : UIView
@property(nonatomic,copy,nullable) void (^onInput)(CGFloat stickX,CGFloat stickY,NSUInteger buttons);
@property(nonatomic,copy,nullable) void (^onInventoryTap)(BOOL upper,BOOL tab,NSInteger index);
@property(nonatomic,copy,nullable) void (^onInventoryCancel)(void);
- (void)cancelAllInputs;
- (void)setGameMenuMode:(BOOL)menu;
@end
NS_ASSUME_NONNULL_END
