// 窗口内多格式文档拖放桥接：为 Blood 原生 Metal 视图（UiMetalView）注册 NSDraggingDestination。
// 不覆盖任何鼠标、键盘或 IME 处理；接收到的 PDF 路径写入共享收件箱，由 Blood GUI 轮询加入队列。
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <sys/stat.h>
#import <unistd.h>

static volatile int g_drop_hover_count = 0;

static void write_paths_to_inbox(NSArray<NSString *> *paths) {
    if (paths.count == 0) return;
    NSString *inbox = @"/tmp/pdf2excel_open_inbox";
    [[NSFileManager defaultManager] createDirectoryAtPath:inbox
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    NSTimeInterval ts = [[NSDate date] timeIntervalSince1970];
    NSString *name = [NSString stringWithFormat:@"drop_%0.6f_%d.txt", ts, (int)getpid()];
    NSString *full = [inbox stringByAppendingPathComponent:name];
    NSString *body = [[paths componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"];
    [body writeToFile:full atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static BOOL is_pdf_or_dir(NSString *p) {
    struct stat st;
    if (stat(p.fileSystemRepresentation, &st) != 0) return NO;
    if (S_ISDIR(st.st_mode)) return YES;
    NSString *ext = [p.pathExtension lowercaseString];
    static NSSet *supported = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        supported = [NSSet setWithArray:@[@"pdf", @"docx", @"xlsx", @"csv", @"tsv", @"json", @"md", @"markdown", @"txt"]];
    });
    return [supported containsObject:ext];
}

static NSArray<NSString *> *filtered_urls(id<NSDraggingInfo> sender) {
    NSPasteboard *pb = sender.draggingPasteboard;
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    NSArray<NSPasteboardItem *> *items = [pb pasteboardItems];
    for (NSPasteboardItem *item in items) {
        NSString *urlStr = [item stringForType:NSPasteboardTypeFileURL];
        NSString *path = nil;
        if (urlStr.length > 0) {
            NSURL *u = [NSURL URLWithString:urlStr];
            if (u.isFileURL) path = u.path;
        }
        if (path.length > 0 && is_pdf_or_dir(path)) {
            [out addObject:path];
        }
    }
    if (out.count == 0) {
        NSArray<NSString *> *names = [pb propertyListForType:NSFilenamesPboardType];
        for (id obj in names) {
            if ([obj isKindOfClass:[NSString class]] && is_pdf_or_dir(obj)) {
                [out addObject:obj];
            }
        }
    }
    return out;
}

static NSDragOperation p2e_draggingEntered(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd;
    if (filtered_urls(sender).count > 0) {
        g_drop_hover_count = 1;
        return NSDragOperationCopy;
    }
    return NSDragOperationNone;
}

static NSDragOperation p2e_draggingUpdated(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd;
    if (filtered_urls(sender).count > 0) {
        g_drop_hover_count = 1;
        return NSDragOperationCopy;
    }
    g_drop_hover_count = 0;
    return NSDragOperationNone;
}

static void p2e_draggingExited(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd; (void)sender;
    g_drop_hover_count = 0;
}

static BOOL p2e_prepareForDragOperation(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd; (void)sender;
    return YES;
}

static BOOL p2e_performDragOperation(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd;
    g_drop_hover_count = 0;
    NSArray<NSString *> *files = filtered_urls(sender);
    if (files.count > 0) {
        write_paths_to_inbox(files);
        return YES;
    }
    return NO;
}

static void p2e_concludeDragOperation(id self, SEL _cmd, id<NSDraggingInfo> sender) {
    (void)self; (void)_cmd; (void)sender;
    g_drop_hover_count = 0;
}

static void install_on_view(NSView *v) {
    if (!v) return;
    Class cls = object_getClass(v);
    // class_addMethod 不覆盖类自身已有实现；UiMetalView 本身未实现拖放协议方法，故恰好只添加一次。
    class_addMethod(cls, @selector(draggingEntered:), (IMP)p2e_draggingEntered, "Q@:@");
    class_addMethod(cls, @selector(draggingUpdated:), (IMP)p2e_draggingUpdated, "Q@:@");
    class_addMethod(cls, @selector(draggingExited:), (IMP)p2e_draggingExited, "v@:@");
    class_addMethod(cls, @selector(prepareForDragOperation:), (IMP)p2e_prepareForDragOperation, "B@:@");
    class_addMethod(cls, @selector(performDragOperation:), (IMP)p2e_performDragOperation, "B@:@");
    class_addMethod(cls, @selector(concludeDragOperation:), (IMP)p2e_concludeDragOperation, "v@:@");
    NSArray<NSPasteboardType> *types = @[ NSPasteboardTypeFileURL, NSFilenamesPboardType ];
    if (![v.registeredDraggedTypes containsObject:NSPasteboardTypeFileURL]) {
        [v registerForDraggedTypes:types];
    }
}

static void collect_metal_views(NSView *root) {
    if (!root) return;
    if ([NSStringFromClass(object_getClass(root)) hasSuffix:@"MetalView"]) {
        install_on_view(root);
    }
    for (NSView *sub in root.subviews) collect_metal_views(sub);
}

int pdf2excel_drop_attach(void) {
    @autoreleasepool {
        for (NSWindow *w in [NSApp windows]) {
            collect_metal_views(w.contentView);
        }
        return g_drop_hover_count;
    }
}

int pdf2excel_drop_hover_state(void) {
    return g_drop_hover_count;
}

// 接收 macOS 系统「打开方式 / 双击 / 拖到 Dock 图标」投递的文件（delegate 为 UiAppDelegate）。
static void p2e_application_openFiles(id self, SEL _cmd, NSApplication *sender, NSArray<NSString *> *filenames) {
    (void)self; (void)_cmd; (void)sender;
    if (filenames.count > 0) {
        write_paths_to_inbox(filenames);
    }
    // 不调用 replyToOpenOrPrint:，由 AppKit 自动向 LaunchServices 回复成功
}

static void p2e_application_openFile_unused(void) {}

int pdf2excel_install_open_delegate(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        id<NSApplicationDelegate> delegate = app.delegate;
        if (!delegate) return 0;
        Class cls = object_getClass(delegate);
        class_addMethod(cls, @selector(application:openFiles:), (IMP)p2e_application_openFiles, "v@:@O@");
        return 1;
    }
}
