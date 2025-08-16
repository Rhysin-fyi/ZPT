const std = @import("std");
const luaz = @import("luaz");
const main = @import("main.zig");

const Lua = luaz.Lua;

var current_lua: ?Lua = null;

pub const LuaHandlerError = error{
    InvalidPlugin,
    NoSetKey,
    NoSetVal,
    LuaNotLoaded,
    PluginNotLoaded,
};

const PluginCmds = enum {
    get,
    set,
    help,
    run,
    quit,
};

fn showHelpPlugin(stdout: std.fs.File.Writer, plugin: []const u8) !void {
    try stdout.print(
        \\Available commands for {s}:
        \\    help - show this message
        \\    quit - return to main REPL
        \\    run  - BROKEN
        \\    get  - see lua options
        \\    set <LUA_OPT> <VALUE> 
    ++ "\n\n", .{plugin});
}

pub fn handlePlugin(ctx: *main.GlobalState) !void {
    _ = ctx;
    // const lua = current_lua orelse return LuaHandlerError.LuaNotLoaded;
    // const safe_plugin_name = ctx.plugin_name orelse return LuaHandlerError.PluginNotLoaded;

    // // TODO: build a while loop around this
    // const plugin_cmd = try ctx.cmd_parser.parseInputEnum(PluginCmds);

    // try switch (plugin_cmd) {
    //     .get => _ = try getOptions(lua),
    //     .set => {
    //         const key = try std.fmt.allocPrintZ(ctx.allocator, "{s}", .{
    //             ctx.cmd_parser.parseNext() orelse return LuaHandlerError.NoSetKey,
    //         });
    //         defer ctx.allocator.free(key);
    //         const val = ctx.cmd_parser.parseNext() orelse return LuaHandlerError.NoSetVal;

    //         _ = try setOption(lua, key, val);
    //     },
    //     .help => showHelpPlugin(ctx.stdout, safe_plugin_name),
    //     .run => unreachable, //TODO implement
    //     .quit => cleanupPlugin(ctx, lua),
    // };
}

// called from main repl: load <plugin>
pub fn initPlugin(ctx: *main.GlobalState) !void {
    ctx.plugin_name = try ctx.allocator.dupe(u8, ctx.cmd_parser.parseNext() orelse return LuaHandlerError.InvalidPlugin);
    //ctx.sub_state = .Plugin;

    const plugin_path = try std.fmt.allocPrintZ(
        ctx.allocator,
        "./scripts/{s}.zpt",
        .{ctx.plugin_name.?},
    );
    const file = try std.fs.cwd().openFile(plugin_path, .{});
    defer file.close();

    var buf_reader = std.io.bufferedReader(file.reader());
    const reader = buf_reader.reader();

    var line = std.ArrayList(u8).init(ctx.allocator);
    defer line.deinit();
    const writer = line.writer();

    var line_n: usize = 0;
    while (reader.streamUntilDelimiter(writer, '\n', null)) {
        defer line.clearRetainingCapacity();
        line_n += 1;

        std.debug.print("{d}--{s}\n", .{ line_n, line.items });
    } else |err| switch (err) {
        error.EndOfStream => { // end of file
            if (line.items.len > 0) {
                line_n += 1;
                std.debug.print("{d}--{s}\n", .{ line_n, line.items });
            }
        },
        else => return err, // Propagate error
    }

    defer ctx.allocator.free(plugin_path);
    try ctx.stdout.print("Loading {s}\n\n", .{ctx.plugin_name.?});

    var lua: Lua = undefined;
    if (current_lua) |_lua| {
        lua = _lua;
    } else {
        current_lua = try Lua.init(&ctx.allocator);
        lua = current_lua.?;
    }

    lua.openLibs();

    try showHelpPlugin(ctx.stdout, ctx.plugin_name.?);
}

// fn cleanupPlugin(ctx: *main.GlobalState, lua: *Lua) void {
//     lua.deinit();
//     current_lua = null;
//     ctx.allocator.free(ctx.plugin_name.?);
//     ctx.plugin_name = null;
//     ctx.sub_state = .Default;
// }

// fn setOption(lua: *Lua, key: [:0]const u8, val: []const u8) !void {
//     _ = try lua.getGlobal("options");
//     if (!lua.isTable(-1)) {
//         std.debug.print("Error: options is not a table\n", .{});
//         lua.pop(1);
//         return;
//     }

//     _ = lua.pushString(val);
//     lua.setField(-2, key);
//     // _ = val;
//     // _ = key;
//     lua.pop(1);
// }

// fn getOptions(lua: *Lua) !void {
//     _ = try lua.getGlobal("options");
//     if (!lua.isTable(-1)) {
//         _ = lua.pushString("Expected a table as argument");
//         _ = lua.raiseError();
//         return 0;
//     }

//     lua.pushNil();
//     std.debug.print("Printing options...\n\n", .{});
//     while (lua.next(1)) {
//         const key = lua.toString(-2) catch "<non-string key>";
//         const val = if (lua.isString(-1))
//             lua.toString(-1) catch "<invalid>"
//         else
//             "<non-string/non-number>";

//         std.debug.print("Option: {s} = {s}\n", .{ key, val });

//         lua.pop(1);
//     }
// }
