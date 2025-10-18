const std = @import("std");

const Tag = enum(u3) { con, dup, era };

const MAX_PORTS = 4;

const Port = packed struct {
    port: u2,
    index: u30,
};

const Agent = struct {
    payload: u61,
    tag: Tag,
    ports: [MAX_PORTS]Port,
};

const Network = struct {
    allocator: *std.mem.Allocator,
    agents: std.ArrayList(Agent),

    pub fn init(allocator: *std.mem.Allocator) !Network {
        return Network{
            .allocator = allocator,
            .agents = try std.ArrayList(Agent).initCapacity(allocator.*, 1024),
        };
    }

    pub fn add(self: *Network, agent: Agent) !u30 {
        try self.agents.append(self.allocator.*, agent);
        return @intCast(self.agents.items.len - 1);
    }

    pub fn get(self: *Network, index: u30) *Agent {
        return &self.agents.items[index];
    }

    pub fn link(self: *Network, a: Port, b: Port) void {
        std.debug.assert(a != b);

        var first = self.get(a.index);
        var second = self.get(b.index);

        first.ports[a.port] = b;
        second.ports[b.port] = a;

        return;
    }

    pub fn find_cut(self: *Network, start: u30) ?struct { first: u30, second: u30 } {
        var this = start;
        var last = self.get(start).ports[0].index;

        while (true) {
            const agent = self.get(this);
            if (agent.*.ports[0].index == last)
                break;
            last = this;
            this = agent.ports[0].index;
        }

        return .{ .first = this, .second = last };
    }
};

pub fn main() !void {
    const a = Agent{
        .payload = 0,
        .tag = .con,
        .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** 4,
    };

    const b = Agent{
        .payload = 0,
        .tag = .dup,
        .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** 4,
    };

    var gpa = std.heap.page_allocator;
    var net = try Network.init(&gpa);

    const aidx = try net.add(a);
    const bidx = try net.add(b);

    net.link(Port{
        .index = aidx,
        .port = 0,
    }, Port{ .index = bidx, .port = 0 });

    const cut = net.find_cut(aidx);
    std.debug.print("Hello, world! {?}\n", .{cut});
}
