// SPDX-License-Identifier: Apache-2.0
#import <UIKit/UIKit.h>
#import "Discovery.h"
#import "Player.h"

@interface DiagnosticController : UITableViewController <UIAlertViewDelegate>
@end

@implementation DiagnosticController {
    LADiscovery *_discovery;
    LAPlayer *_player;
    NSArray *_receivers;
    NSArray *_files;
    NSString *_selection;
    NSString *_status;
    UIAlertView *_pinAlert;
    NSUInteger _scanGeneration;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"LegacyAirPlay 2";
    self.tableView.rowHeight = 48;
    _discovery = [LADiscovery new];
    _player = [LAPlayer new];
    __weak DiagnosticController *weakSelf = self;
    _discovery.updated = ^(NSArray *items) { [weakSelf foundReceivers:items]; };
    _discovery.failed = ^{ [weakSelf showStatus:@"Échec de la recherche Bonjour."]; };
    _player.statusChanged = ^(NSString *status) { [weakSelf showStatus:status]; };
    _player.finished = ^(NSString *status) { [weakSelf endPlayback:status]; };
    _player.pinRequired = ^(NSString *name) { [weakSelf askForPIN:name]; };
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(wake)
        name:UIApplicationDidBecomeActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(sleep)
        name:UIApplicationDidEnterBackgroundNotification object:nil];
    [self refresh];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (NSURL *)documentsDirectory {
    return [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
}

- (void)refresh {
    if (_player.running) return;
    NSArray *urls = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[self documentsDirectory]
        includingPropertiesForKeys:@[NSURLIsRegularFileKey] options:NSDirectoryEnumerationSkipsHiddenFiles error:NULL];
    NSMutableArray *files = [NSMutableArray new];
    NSSet *extensions = [NSSet setWithArray:@[@"wav", @"mp3", @"m4a", @"aac", @"caf", @"aif", @"aiff"]];
    for (NSURL *file in urls) {
        NSNumber *regular = nil;
        [file getResourceValue:&regular forKey:NSURLIsRegularFileKey error:NULL];
        if (regular.boolValue && [extensions containsObject:file.pathExtension.lowercaseString]) [files addObject:file];
    }
    _files = [files sortedArrayUsingComparator:^NSComparisonResult(NSURL *lhs, NSURL *rhs) {
        return [lhs.lastPathComponent localizedCaseInsensitiveCompare:rhs.lastPathComponent];
    }];
    _receivers = @[];
    [self showStatus:@"Recherche des enceintes sur le réseau local…"];
    [_discovery start];
    NSUInteger generation = ++_scanGeneration;
    __weak DiagnosticController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [weakSelf finishInitialScan:generation];
    });
}

- (void)finishInitialScan:(NSUInteger)generation {
    if (generation == _scanGeneration && !_receivers.count && !_player.running)
        [self showStatus:@"Aucune annonce AirPlay 2. Vérifiez le Wi-Fi puis actualisez."];
}

- (void)wake { [self refresh]; }
- (void)sleep {
    ++_scanGeneration;
    [_discovery stop];
    [_player stop];
    [self closePIN];
}

- (void)showStatus:(NSString *)status {
    _status = [status copy];
    [self.tableView reloadData];
}

- (void)foundReceivers:(NSArray *)items {
    BOOL wasEmpty = _receivers.count == 0;
    _receivers = items;
    if (!_player.running && items.count && wasEmpty)
        [self showStatus:@"Choisissez une enceinte pour lancer un test."];
    else
        [self.tableView reloadData];
}

- (LAReceiver *)selectedReceiver {
    for (LAReceiver *receiver in _receivers)
        if ([receiver.key isEqualToString:_selection] && !receiver.availability) return receiver;
    return nil;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 4; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return _receivers.count;
        case 1: return 1 + (_player.running ? 0 : _files.count);
        default: return 1;
    }
}

- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    return @[@"Enceintes AirPlay 2", @"Lecture", @"État", @"Association"][section];
}

- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"La compatibilité annoncée est vérifiée à la connexion.";
    if (section == 1 && !_files.count && !_player.running)
        return @"Ajoutez un fichier WAV, MP3, AAC ou ALAC avec le partage de fichiers USB, puis actualisez.";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"row"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"row"];
    cell.textLabel.font = [UIFont systemFontOfSize:16];
    cell.textLabel.numberOfLines = index.section == 2 ? 3 : 1;
    cell.textLabel.textColor = [UIColor blackColor];
    cell.detailTextLabel.text = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    BOOL enabled = !_player.running;
    switch (index.section) {
        case 0: {
            LAReceiver *receiver = _receivers[index.row];
            BOOL selected = [[self selectedReceiver].key isEqualToString:receiver.key];
            cell.textLabel.text = receiver.name;
            cell.detailTextLabel.text = receiver.availability ?: receiver.model;
            cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            cell.accessibilityTraits = selected ? UIAccessibilityTraitSelected : 0;
            enabled = enabled && !receiver.availability;
            break;
        }
        case 1:
            enabled = _player.running || [self selectedReceiver] != nil;
            cell.textLabel.text = _player.running ? @"Arrêter l’envoi" :
                index.row == 0 ? @"Envoyer le signal de test" : [_files[index.row - 1] lastPathComponent];
            break;
        case 2:
            enabled = NO;
            cell.textLabel.text = _status;
            break;
        case 3:
            cell.textLabel.text = @"Effacer les associations locales";
            break;
    }
    if (index.section != 0) cell.accessibilityTraits = index.section == 2 ? UIAccessibilityTraitStaticText : 0;
    if (!enabled && index.section != 2) {
        cell.textLabel.textColor = [UIColor darkGrayColor];
        cell.accessibilityTraits |= UIAccessibilityTraitNotEnabled;
    }
    cell.selectionStyle = enabled ? UITableViewCellSelectionStyleBlue : UITableViewCellSelectionStyleNone;
    return cell;
}

- (CGFloat)tableView:(UITableView *)table heightForRowAtIndexPath:(NSIndexPath *)index {
    return index.section == 2 ? 76 : 48;
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index {
    [table deselectRowAtIndexPath:index animated:YES];
    if (index.section == 1 && _player.running) {
        [_player stop];
        [self closePIN];
        [self showStatus:@"Arrêt de l’envoi…"];
        return;
    }
    if (_player.running) return;
    if (index.section == 0) {
        LAReceiver *receiver = _receivers[index.row];
        if (receiver.availability) return;
        _selection = [receiver.key copy];
        [self showStatus:[NSString stringWithFormat:@"%@ sélectionnée.", receiver.name]];
    } else if (index.section == 1) {
        LAReceiver *receiver = [self selectedReceiver];
        if (!receiver) return;
        NSURL *file = index.row ? _files[index.row - 1] : nil;
        [_player play:file onReceiver:receiver];
        self.navigationItem.rightBarButtonItem.enabled = NO;
        [self.tableView reloadData];
    } else if (index.section == 3) {
        UIAlertView *confirm = [[UIAlertView alloc] initWithTitle:@"Effacer les associations ?"
            message:@"Vous devrez ressaisir le code des enceintes qui en demandent un."
            delegate:self cancelButtonTitle:@"Annuler" otherButtonTitles:@"Effacer", nil];
        [confirm show];
    }
}

- (void)askForPIN:(NSString *)receiver {
    _pinAlert = [[UIAlertView alloc] initWithTitle:@"Code AirPlay"
        message:[NSString stringWithFormat:@"Saisissez le code affiché par %@.", receiver]
        delegate:self cancelButtonTitle:@"Annuler" otherButtonTitles:@"Connecter", nil];
    _pinAlert.alertViewStyle = UIAlertViewStyleSecureTextInput;
    UITextField *field = [_pinAlert textFieldAtIndex:0];
    field.keyboardType = UIKeyboardTypeNumberPad;
    field.accessibilityLabel = @"Code AirPlay à quatre chiffres";
    [_pinAlert show];
}

- (BOOL)alertViewShouldEnableFirstOtherButton:(UIAlertView *)alert {
    if (alert != _pinAlert) return YES;
    NSString *pin = [alert textFieldAtIndex:0].text;
    NSCharacterSet *forbidden = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    return pin.length == 4 && [pin rangeOfCharacterFromSet:forbidden].location == NSNotFound;
}

- (void)alertView:(UIAlertView *)alert clickedButtonAtIndex:(NSInteger)index {
    if (alert == _pinAlert) {
        if (index == alert.cancelButtonIndex) [_player stop];
        else [_player submitPIN:[alert textFieldAtIndex:0].text];
        _pinAlert = nil;
    } else if (index != alert.cancelButtonIndex) {
        [self showStatus:[_player forgetReceivers] ? @"Associations locales effacées." : @"Le trousseau est indisponible."];
    }
}

- (void)closePIN {
    _pinAlert.delegate = nil;
    [_pinAlert dismissWithClickedButtonIndex:_pinAlert.cancelButtonIndex animated:YES];
    _pinAlert = nil;
}

- (void)endPlayback:(NSString *)status {
    [self closePIN];
    [self showStatus:status];
    self.navigationItem.rightBarButtonItem.enabled = YES;
}
@end

@interface DiagnosticDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation DiagnosticDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    DiagnosticController *diagnostic = [[DiagnosticController alloc] initWithStyle:UITableViewStyleGrouped];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:diagnostic];
    self.window.rootViewController = navigation;
    [self.window makeKeyAndVisible];
    NSLog(@"[LegacyAirPlay2] Diagnostic UI started");
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([DiagnosticDelegate class]));
    }
}
