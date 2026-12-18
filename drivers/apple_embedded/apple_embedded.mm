/**************************************************************************/
/*  apple_embedded.mm                                                     */
/**************************************************************************/
/*                         This file is part of:                          */
/*                             GODOT ENGINE                               */
/*                        https://godotengine.org                         */
/**************************************************************************/
/* Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md). */
/* Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.                  */
/*                                                                        */
/* Permission is hereby granted, free of charge, to any person obtaining  */
/* a copy of this software and associated documentation files (the        */
/* "Software"), to deal in the Software without restriction, including    */
/* without limitation the rights to use, copy, modify, merge, publish,    */
/* distribute, sublicense, and/or sell copies of the Software, and to     */
/* permit persons to whom the Software is furnished to do so, subject to  */
/* the following conditions:                                              */
/*                                                                        */
/* The above copyright notice and this permission notice shall be         */
/* included in all copies or substantial portions of the Software.        */
/*                                                                        */
/* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,        */
/* EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF     */
/* MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. */
/* IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY   */
/* CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,   */
/* TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE      */
/* SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.                 */
/**************************************************************************/

#import "apple_embedded.h"

#include "core/object/class_db.h"
#import "drivers/apple_embedded/godot_app_delegate_service_apple_embedded.h"
#import "drivers/apple_embedded/godot_view_controller.h"

#import <CoreHaptics/CoreHaptics.h>
#import <UIKit/UIKit.h>
#ifdef IOS_ENABLED
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#endif
#include <sys/sysctl.h>

void AppleEmbedded::_bind_methods() {
	ClassDB::bind_method(D_METHOD("get_rate_url", "app_id"), &AppleEmbedded::get_rate_url);
	ClassDB::bind_method(D_METHOD("supports_haptic_engine"), &AppleEmbedded::supports_haptic_engine);
	ClassDB::bind_method(D_METHOD("start_haptic_engine"), &AppleEmbedded::start_haptic_engine);
	ClassDB::bind_method(D_METHOD("stop_haptic_engine"), &AppleEmbedded::stop_haptic_engine);
	ClassDB::bind_method(D_METHOD("resolve_authorized_folder", "storage_key"), &AppleEmbedded::resolve_authorized_folder);
	ClassDB::bind_method(D_METHOD("request_folder_selection", "storage_key", "required_file"), &AppleEmbedded::request_folder_selection);
	ClassDB::bind_method(D_METHOD("consume_folder_selection_result"), &AppleEmbedded::consume_folder_selection_result);
}

bool AppleEmbedded::supports_haptic_engine() {
	if (@available(iOS 13, *)) {
		id<CHHapticDeviceCapability> capabilities = [CHHapticEngine capabilitiesForHardware];
		return capabilities.supportsHaptics;
	}

	return false;
}

CHHapticEngine *AppleEmbedded::get_haptic_engine_instance() API_AVAILABLE(ios(13)) {
	if (haptic_engine == nullptr) {
		NSError *error = nullptr;
		haptic_engine = [[CHHapticEngine alloc] initAndReturnError:&error];

		if (!error) {
			[haptic_engine setAutoShutdownEnabled:true];
		} else {
			haptic_engine = nullptr;
			NSLog(@"Could not initialize haptic engine: %@", error);
		}
	}

	return haptic_engine;
}

void AppleEmbedded::vibrate_haptic_engine(float p_duration_seconds, float p_amplitude) API_AVAILABLE(ios(13)) {
	if (@available(iOS 13, *)) { // We need the @available check every time to make the compiler happy...
		if (supports_haptic_engine()) {
			CHHapticEngine *cur_haptic_engine = get_haptic_engine_instance();
			if (cur_haptic_engine) {
				NSDictionary *hapticDict;
				if (p_amplitude < 0) {
					hapticDict = @{
						CHHapticPatternKeyPattern : @[
							@{CHHapticPatternKeyEvent : @{
								CHHapticPatternKeyEventType : CHHapticEventTypeHapticContinuous,
								CHHapticPatternKeyTime : @(CHHapticTimeImmediate),
								CHHapticPatternKeyEventDuration : @(p_duration_seconds),
							},
							},
						],
					};
				} else {
					hapticDict = @{
						CHHapticPatternKeyPattern : @[
							@{CHHapticPatternKeyEvent : @{
								CHHapticPatternKeyEventType : CHHapticEventTypeHapticContinuous,
								CHHapticPatternKeyTime : @(CHHapticTimeImmediate),
								CHHapticPatternKeyEventDuration : @(p_duration_seconds),
								CHHapticPatternKeyEventParameters : @[
									@{
										CHHapticPatternKeyParameterID : @("HapticIntensity"),
										CHHapticPatternKeyParameterValue : @(p_amplitude)
									},
								],
							},
							},
						],
					};
				}

				NSError *error = nil;
				CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithDictionary:hapticDict error:&error];
				if (error) {
					NSLog(@"Could not vibrate using haptic engine: %@", error);
					return;
				}
				id player = [cur_haptic_engine createPlayerWithPattern:pattern error:&error];
				if (error) {
					NSLog(@"Could not vibrate using haptic engine: %@", error);
					return;
				}
				[player startAtTime:0 error:&error];
				if (error) {
					NSLog(@"Could not vibrate using haptic engine: %@", error);
					return;
				}
			}

			return;
		}
	}

	NSLog(@"Haptic engine is not supported");
}

void AppleEmbedded::start_haptic_engine() {
	if (@available(iOS 13, *)) {
		if (supports_haptic_engine()) {
			CHHapticEngine *cur_haptic_engine = get_haptic_engine_instance();
			if (cur_haptic_engine) {
				[cur_haptic_engine startWithCompletionHandler:^(NSError *returnedError) {
					if (returnedError) {
						NSLog(@"Could not start haptic engine: %@", returnedError);
					}
				}];
			}

			return;
		}
	}

	NSLog(@"Haptic engine is not supported");
}

void AppleEmbedded::stop_haptic_engine() {
	if (@available(iOS 13, *)) {
		if (supports_haptic_engine()) {
			CHHapticEngine *cur_haptic_engine = get_haptic_engine_instance();
			if (cur_haptic_engine) {
				[cur_haptic_engine stopWithCompletionHandler:^(NSError *returnedError) {
					if (returnedError) {
						NSLog(@"Could not stop haptic engine: %@", returnedError);
					}
				}];
			}

			return;
		}
	}

	NSLog(@"Haptic engine is not supported");
}

void AppleEmbedded::alert(const char *p_alert, const char *p_title) {
	NSString *title = [NSString stringWithUTF8String:p_title];
	NSString *message = [NSString stringWithUTF8String:p_alert];

	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	UIAlertAction *button = [UIAlertAction actionWithTitle:@"OK"
													 style:UIAlertActionStyleCancel
												   handler:^(id){
												   }];

	[alert addAction:button];

	[GDTAppDelegateService.viewController presentViewController:alert animated:YES completion:nil];
}

String AppleEmbedded::get_model() const {
	// [[UIDevice currentDevice] model] only returns "iPad" or "iPhone".
	size_t size;
	sysctlbyname("hw.machine", nullptr, &size, nullptr, 0);
	char *model = (char *)malloc(size);
	if (model == nullptr) {
		return "";
	}
	sysctlbyname("hw.machine", model, &size, nullptr, 0);
	NSString *platform = [NSString stringWithCString:model encoding:NSUTF8StringEncoding];
	free(model);
	const char *str = [platform UTF8String];
	return String::utf8(str != nullptr ? str : "");
}

String AppleEmbedded::get_rate_url(int p_app_id) const {
	String app_url_path = "itms-apps://itunes.apple.com/app/idAPP_ID";

	String ret = app_url_path.replace("APP_ID", String::num_int64(p_app_id));

	print_verbose(vformat("Returning rate url %s", ret));
	return ret;
}

#ifdef IOS_ENABLED

namespace {
	const int FolderSelectionNone = 0;
	const int FolderSelectionSelected = 1;
	const int FolderSelectionCancelled = 2;
	const int FolderSelectionMissingData = 3;
	const int FolderSelectionUnavailable = 4;

	NSString *GetFolderBookmarkKey(const String &p_storage_key) {
		if (p_storage_key.is_empty()) {
			return @"DotNetPal.FolderBookmark";
		}
		return [@"DotNetPal.FolderBookmark." stringByAppendingString:[NSString stringWithUTF8String:p_storage_key.utf8().get_data()]];
	}

	// Every grant resolved in this process stays accessible until exit: game data
	// files are reopened throughout play.
	NSMutableDictionary<NSString *, NSURL *> *AuthorizedFolders() {
		static NSMutableDictionary<NSString *, NSURL *> *folders = [NSMutableDictionary dictionary];
		return folders;
	}

	void KeepAuthorizedFolder(NSURL *p_folder, NSString *p_key) {
		NSURL *previous = AuthorizedFolders()[p_key];
		if (previous != nil && previous != p_folder) {
			[previous stopAccessingSecurityScopedResource];
		}
		AuthorizedFolders()[p_key] = p_folder;
	}

	NSData *CreateFolderBookmark(NSURL *p_folder) {
		return [p_folder bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark
			includingResourceValuesForKeys:nil
							 relativeToURL:nil
									 error:nil];
	}

	int FolderSelectionResult = FolderSelectionNone;
	bool FolderSelectionPending = false;
}

@interface GDFolderPickerDelegate : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, copy) NSString *requiredFile;
@property (nonatomic, copy) NSString *storageKey;
@end

@implementation GDFolderPickerDelegate

- (void)documentPicker:(UIDocumentPickerViewController *)p_picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)p_urls {
	NSURL *folder = p_urls.firstObject;
	NSString *required_file = self.requiredFile;
	NSString *key = self.storageKey;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		if (folder == nil || ![folder startAccessingSecurityScopedResource]) {
			dispatch_async(dispatch_get_main_queue(), ^{
				FolderSelectionResult = FolderSelectionUnavailable;
				FolderSelectionPending = false;
			});
			return;
		}
		bool readable = true;
		if (required_file.length > 0) {
			NSURL *file_url = [folder URLByAppendingPathComponent:required_file isDirectory:NO];
			readable = [NSFileManager.defaultManager fileExistsAtPath:file_url.path];
		}
		NSData *bookmark = readable ? CreateFolderBookmark(folder) : nil;
		if (!readable || bookmark == nil) {
			[folder stopAccessingSecurityScopedResource];
			dispatch_async(dispatch_get_main_queue(), ^{
				FolderSelectionResult = readable ? FolderSelectionUnavailable : FolderSelectionMissingData;
				FolderSelectionPending = false;
			});
			return;
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			KeepAuthorizedFolder(folder, key);
			[NSUserDefaults.standardUserDefaults setObject:bookmark forKey:key];
			FolderSelectionResult = FolderSelectionSelected;
			FolderSelectionPending = false;
		});
	});
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)p_picker {
	dispatch_async(dispatch_get_main_queue(), ^{
		FolderSelectionResult = FolderSelectionCancelled;
		FolderSelectionPending = false;
	});
}

@end

String AppleEmbedded::resolve_authorized_folder(const String &p_storage_key) const {
	NSString *key = GetFolderBookmarkKey(p_storage_key);
	if (NSURL *folder = AuthorizedFolders()[key]) {
		return String::utf8([folder.path UTF8String]);
	}

	NSData *bookmark = [NSUserDefaults.standardUserDefaults dataForKey:key];
	if (bookmark == nil) {
		return String();
	}

	BOOL stale = NO;
	NSURL *folder = [NSURL URLByResolvingBookmarkData:bookmark
											  options:NSURLBookmarkResolutionWithoutUI | NSURLBookmarkResolutionWithoutImplicitStartAccessing
										relativeToURL:nil
								  bookmarkDataIsStale:&stale
												error:nil];
	if (folder == nil || ![folder startAccessingSecurityScopedResource]) {
		return String();
	}

	KeepAuthorizedFolder(folder, key);
	if (stale) {
		if (NSData *updated = CreateFolderBookmark(folder)) {
			[NSUserDefaults.standardUserDefaults setObject:updated forKey:key];
		}
	}
	return String::utf8([folder.path UTF8String]);
}

void AppleEmbedded::request_folder_selection(const String &p_storage_key, const String &p_required_file) {
	if (FolderSelectionPending) {
		return;
	}
	FolderSelectionPending = true;
	FolderSelectionResult = FolderSelectionNone;
	NSString *required_file = p_required_file.is_empty() ? nil : [NSString stringWithUTF8String:p_required_file.utf8().get_data()];
	NSString *key = GetFolderBookmarkKey(p_storage_key);
	dispatch_async(dispatch_get_main_queue(), ^{
		UIViewController *presenter = GDTAppDelegateService.viewController;
		while (presenter.presentedViewController != nil) {
			presenter = presenter.presentedViewController;
		}
		if (presenter == nil || !presenter.isViewLoaded || presenter.view.window == nil || presenter.isBeingDismissed) {
			FolderSelectionResult = FolderSelectionUnavailable;
			FolderSelectionPending = false;
			return;
		}

		static GDFolderPickerDelegate *delegate = nil;
		if (delegate == nil) {
			delegate = [[GDFolderPickerDelegate alloc] init];
		}
		delegate.requiredFile = required_file;
		delegate.storageKey = key;

		UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeFolder ] asCopy:NO];
		picker.delegate = delegate;
		picker.modalInPresentation = YES;
		[presenter presentViewController:picker animated:YES completion:nil];
	});
}

int AppleEmbedded::consume_folder_selection_result() {
	int result = FolderSelectionResult;
	FolderSelectionResult = FolderSelectionNone;
	return result;
}

#else

String AppleEmbedded::resolve_authorized_folder(const String &p_storage_key) const {
	return String();
}

void AppleEmbedded::request_folder_selection(const String &p_storage_key, const String &p_required_file) {
}

int AppleEmbedded::consume_folder_selection_result() {
	return 0;
}

#endif // IOS_ENABLED

AppleEmbedded::AppleEmbedded() {}
