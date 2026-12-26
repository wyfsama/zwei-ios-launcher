// SPDX-License-Identifier: GPL-2.0-or-later
// Included inside PPSSPPViewController on iOS, 2026-12-23.
- (void)setupZweiTouch {
    zweiTouch_ = [[ZTouchOverlay alloc] initWithFrame:self.view.bounds];
    zweiTouch_.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    zweiTouch_.hidden = YES;
    __block u32 held = 0;
    __block CGPoint previousStick = CGPointZero;
    zweiTouch_.onInput = ^(CGFloat x, CGFloat y, NSUInteger buttons) {
        const u32 keys[] = {CTRL_CIRCLE, CTRL_CROSS, CTRL_SQUARE, CTRL_START};
        u32 next = 0;
        for (size_t i = 0; i < 4; ++i) {
            if (buttons & (1u << i)) next |= keys[i];
        }
        // Supply digital navigation for PSP menus as well as analog movement.
        if (x < -0.5) next |= CTRL_LEFT;
        if (x > 0.5) next |= CTRL_RIGHT;
        if (y < -0.5) next |= CTRL_UP;
        if (y > 0.5) next |= CTRL_DOWN;
        if (next != held) __CtrlUpdateButtons(next & ~held, held & ~next);
        held = next;
        CGPoint stick = CGPointMake(x, y);
        if (!CGPointEqualToPoint(previousStick, stick)) {
            __CtrlSetAnalogXY(CTRL_STICK_LEFT, x, -y);
            previousStick = stick;
        }
    };
    zweiTouch_.onItemCommand = ^(ZItemCommand command) {
        if (GetUIState() != UISTATE_INGAME || __CtrlIsGameInputBlocked()) return;
        if (g_paramSFO.GetValueString("DISC_ID") != "ULJM05392") return;
        const u32 keys[] = {CTRL_LTRIGGER, CTRL_RTRIGGER, CTRL_TRIANGLE, CTRL_CROSS};
        const size_t index = static_cast<size_t>(command);
        if (index >= sizeof(keys)/sizeof(keys[0])) return;
        const u32 key=keys[index];
        // PPSSPP latches unsampled rising edges until the next controller sample.
        // A momentary pulse avoids delayed releases interfering with held HUD buttons.
        if ((held | __CtrlPeekButtons()) & key) return;
        __CtrlUpdateButtons(key, 0);
        __CtrlUpdateButtons(0, key);
    };
    [self.view addSubview:zweiTouch_];
    zweiPause_ = [UIButton buttonWithType:UIButtonTypeSystem];
    [zweiPause_ setImage:[UIImage systemImageNamed:@"pause.circle.fill"] forState:UIControlStateNormal];
    zweiPause_.accessibilityLabel = @"暂停";
    zweiPause_.tintColor = [UIColor colorWithRed:1 green:.93 blue:.74 alpha:1];

    zweiPause_.hidden = YES;
    zweiPause_.translatesAutoresizingMaskIntoConstraints = NO;
    [zweiPause_ addTarget:self action:@selector(pauseZwei:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:zweiPause_];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [zweiPause_.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [zweiPause_.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [zweiPause_.widthAnchor constraintEqualToConstant:54],
        [zweiPause_.heightAnchor constraintEqualToConstant:44]
    ]];
}

- (void)pauseZwei:(UIButton *)sender {
    [zweiTouch_ cancelAllInputs];
    KeyInput key{};
    key.flags = KeyInputFlags::DOWN | KeyInputFlags::UP;
    key.keyCode = NKCODE_BACK;
    key.deviceId = DEVICE_ID_TOUCH;
    NativeKey(key);
}

- (void)refreshZweiTouch {
    BOOL enabled = GetUIState() == UISTATE_INGAME
        && g_paramSFO.GetValueString("DISC_ID") == "ULJM05392";
    if (!enabled && !zweiTouch_.hidden) [zweiTouch_ cancelAllInputs];
    zweiTouch_.hidden = !enabled;
    zweiPause_.hidden = !enabled;
}
