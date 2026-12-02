// SPDX-License-Identifier: Apache-2.0
#import "LASpotifyRoutes.h"
#import "Discovery.h"
#import "Player.h"
#import <AVFoundation/AVFoundation.h>

static char SystemVolumeContext;

@interface LASpotifyRoutes : UITableViewController <UIAlertViewDelegate>
@end

@implementation LASpotifyRoutes {
    LADiscovery *_discovery;
    LAPlayer *_player;
    AVAudioSession *_audioSession;
    NSArray *_receivers;
    LAReceiver *_destination;
    NSString *_detail;
    UIAlertView *_pinAlert;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Sortie audio";
    self.tableView.rowHeight = 48;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePanel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    _player = [LAPlayer new];
    _audioSession = [AVAudioSession sharedInstance];
    [_audioSession addObserver:self forKeyPath:@"outputVolume"
        options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew context:&SystemVolumeContext];
    _discovery = [LADiscovery new];
    __weak LASpotifyRoutes *weakSelf = self;
    _discovery.updated = ^(NSArray *items) { [weakSelf updateReceivers:items]; };
    _discovery.failed = ^{ [weakSelf updateStatus:@"Recherche Bonjour indisponible."]; };
    _player.statusChanged = ^(NSString *status) { [weakSelf updateStatus:status]; };
    _player.pinRequired = ^(NSString *name) { [weakSelf requestPIN:name]; };
    _player.finished = ^(NSString *status) { [weakSelf finish:status]; };
}

- (void)dealloc {
    [_audioSession removeObserver:self forKeyPath:@"outputVolume" context:&SystemVolumeContext];
}

- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object
                       change:(NSDictionary *)change context:(void *)context {
    if (context != &SystemVolumeContext) {
        [super observeValueForKeyPath:path ofObject:object change:change context:context];
        return;
    }
    NSNumber *volume = change[NSKeyValueChangeNewKey];
    if ([volume isKindOfClass:[NSNumber class]]) [_player setLiveVolume:volume.floatValue];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [_discovery stop];
}

- (void)closePanel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)refresh {
    _receivers = @[];
    [self.tableView reloadData];
    [_discovery start];
}

- (void)updateReceivers:(NSArray *)items {
    _receivers = items;
    [self.tableView reloadData];
}

- (void)updateStatus:(NSString *)status {
    _detail = [status copy];
    [self.tableView reloadData];
}

- (void)finish:(NSString *)status {
    _destination = nil;
    _pinAlert.delegate = nil;
    [_pinAlert dismissWithClickedButtonIndex:_pinAlert.cancelButtonIndex animated:NO];
    _pinAlert = nil;
    [self updateStatus:status];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 2; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return section ? _receivers.count : 1;
}

- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    return section ? @"Enceintes AirPlay 2" : nil;
}

- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    if (!section) return _detail;
    return _receivers.count ? nil : @"Recherche sur le Wi-Fi local…";
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"route"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"route"];
    LAReceiver *receiver = index.section ? _receivers[index.row] : nil;
    BOOL selected = receiver ? [receiver.key isEqualToString:_destination.key] : !_destination;
    BOOL disabled = receiver && (receiver.availability || _player.running);
    cell.textLabel.text = receiver ? receiver.name : @"iPhone";
    cell.textLabel.textColor = disabled && !selected ? [UIColor grayColor] : [UIColor blackColor];
    cell.detailTextLabel.text = receiver.availability ?: receiver.model;
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.selectionStyle = disabled ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleBlue;
    cell.accessibilityTraits = selected ? UIAccessibilityTraitSelected : UIAccessibilityTraitNone;
    if (disabled && !selected) cell.accessibilityTraits |= UIAccessibilityTraitNotEnabled;
    return cell;
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
    [table deselectRowAtIndexPath:index animated:YES];
    if (!index.section) {
        if (_player.running) [_player stop];
        return;
    }
    if (_player.running) return;
    LAReceiver *receiver = _receivers[index.row];
    if (receiver.availability) return;
    _destination = receiver;
    [_player setLiveVolume:_audioSession.outputVolume];
    [_player playLiveOnReceiver:receiver];
    [table reloadData];
}

- (void)requestPIN:(NSString *)name {
    if (!self.view.window) {
        [_player stop];
        return;
    }
    _pinAlert = [[UIAlertView alloc] initWithTitle:@"Code AirPlay"
        message:[NSString stringWithFormat:@"Saisis le code affiché par %@.", name]
        delegate:self cancelButtonTitle:@"Annuler" otherButtonTitles:@"Connecter", nil];
    _pinAlert.alertViewStyle = UIAlertViewStyleSecureTextInput;
    [_pinAlert textFieldAtIndex:0].keyboardType = UIKeyboardTypeNumberPad;
    [_pinAlert textFieldAtIndex:0].accessibilityLabel = @"Code AirPlay à quatre chiffres";
    [_pinAlert show];
}

- (BOOL)alertViewShouldEnableFirstOtherButton:(UIAlertView *)alert {
    NSString *pin = [alert textFieldAtIndex:0].text;
    NSCharacterSet *other = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    return pin.length == 4 && [pin rangeOfCharacterFromSet:other].location == NSNotFound;
}

- (void)alertView:(UIAlertView *)alert clickedButtonAtIndex:(NSInteger)index {
    if (alert != _pinAlert) return;
    if (index == alert.cancelButtonIndex) [_player stop];
    else [_player submitPIN:[alert textFieldAtIndex:0].text];
    _pinAlert = nil;
}
@end

UIButton *LASpotifyRouteButton(id target, SEL action, CGRect frame, UIColor *color) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = frame;
    [button setTitle:@"AirPlay" forState:UIControlStateNormal];
    [button setTitleColor:color forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    button.accessibilityLabel = @"Sortie AirPlay";
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

void LAPresentSpotifyRoutes(UIViewController *presenter) {
    static UINavigationController *panel;
    if (!panel) panel = [[UINavigationController alloc] initWithRootViewController:
        [[LASpotifyRoutes alloc] initWithStyle:UITableViewStyleGrouped]];
    if (!panel.presentingViewController) [presenter presentViewController:panel animated:YES completion:nil];
}
