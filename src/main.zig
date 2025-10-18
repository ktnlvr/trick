const std = @import("std");

const Tag = enum(u8) {
    nil,
    con,
    dup,
    era,
    dum,

    fn to_string(tag: Tag) []const u8 {
        switch (tag) {
            .con => return "con",
            .dup => return "dup",
            .era => return "era",
            .dum => return "dum",
            .nil => return "nil",
        }
    }
};

const MAX_PORTS = 3;

const Port = packed struct {
    port: u2,
    index: u30,

    pub fn init(index: u30, port: u2) Port {
        return Port{ .port = port, .index = index };
    }
};

const Agent = struct {
    payload: u61,
    tag: Tag,

    // NOTE(Artur): Clockwise port numbering
    ports: [MAX_PORTS]Port,

    pub fn new(tag: Tag) Agent {
        return Agent{ .tag = tag, .payload = 0, .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** MAX_PORTS };
    }

    pub fn new_dummy(payload: u61) Agent {
        return Agent{ .tag = .dum, .payload = payload, .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** MAX_PORTS };
    }

    pub fn clear(self: *Agent) void {
        self.tag = .nil;
        self.payload = 0;
        self.ports = [_]Port{Port{ .index = 0, .port = 0 }} ** MAX_PORTS;
    }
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

    pub fn reduce(self: *Network, _a: u30, _b: u30) !void {
        var a = _a;
        var b = _b;
        const first = self.get(a);
        const second = self.get(b);

        std.debug.assert(first.ports[0].index == b and second.ports[0].index == a);

        if (@intFromEnum(second.tag) < @intFromEnum(first.tag)) {
            std.mem.swap(Agent, first, second);
            std.mem.swap(u30, &a, &b);
        }

        std.debug.print("{} {}\n", .{ first.tag, second.tag });

        if (first.tag == Tag.con and second.tag == Tag.dup) {
            const x = try self.add(Agent.new(Tag.con));
            const y = try self.add(Agent.new(Tag.con));
            const z = try self.add(Agent.new(Tag.dup));
            const w = try self.add(Agent.new(Tag.dup));

            const d1 = first.ports[1].index;
            const d2 = first.ports[2].index;
            const d3 = second.ports[1].index;
            const d4 = second.ports[2].index;

            self.link(Port.init(x, 0), Port.init(d1, 0));
            self.link(Port.init(y, 0), Port.init(d2, 0));
            self.link(Port.init(z, 0), Port.init(d3, 0));
            self.link(Port.init(w, 0), Port.init(d4, 0));

            self.link(Port.init(x, 1), Port.init(z, 1));
            self.link(Port.init(y, 2), Port.init(w, 2));
            self.link(Port.init(z, 2), Port.init(y, 1));
            self.link(Port.init(w, 1), Port.init(x, 2));

            self.clear_agent(a);
            self.clear_agent(b);
        }
    }

    pub fn clear_agent(self: *Network, index: u30) void {
        const agent = self.get(index);

        for (agent.ports) |port| {
            if (port.index != index and port.index != 0) {
                const neighbor = self.get(port.index);
                for (neighbor.ports[0..]) |*nport| {
                    if (nport.index == index) {
                        nport.* = Port.init(0, 0);
                    }
                }
            }
        }

        agent.clear();
    }

    pub fn print_net(self: *Network) void {
        var i: usize = 0;
        while (i < self.agents.items.len) : (i += 1) {
            const agent = self.agents.items[i];

            std.debug.print("{d}: .{s} ports={{", .{ i, agent.tag.to_string() });

            var j: usize = 0;
            while (j < MAX_PORTS) : (j += 1) {
                const p = agent.ports[j];
                std.debug.print("{d}:{d}", .{ p.port, p.index });
                if (j != MAX_PORTS - 1) std.debug.print(",", .{});
            }
            std.debug.print("}}\n", .{});
        }
    }
};

pub fn main() !void {
    var gpa = std.heap.page_allocator;
    var net = try Network.init(&gpa);

    const r1 = Agent.new_dummy(1);
    const r2 = Agent.new_dummy(2);
    const r3 = Agent.new_dummy(3);
    const r4 = Agent.new_dummy(4);

    const r1i = try net.add(r1);
    const r2i = try net.add(r2);
    const r3i = try net.add(r3);
    const r4i = try net.add(r4);

    const a = Agent{
        .payload = 0,
        .tag = .con,
        .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** MAX_PORTS,
    };

    const b = Agent{
        .payload = 0,
        .tag = .dup,
        .ports = [_]Port{Port{ .index = 0, .port = 0 }} ** MAX_PORTS,
    };

    const ai = try net.add(a);
    const bi = try net.add(b);

    net.link(Port{
        .index = ai,
        .port = 0,
    }, Port{ .index = bi, .port = 0 });

    net.link(Port.init(r1i, 0), Port.init(ai, 1));
    net.link(Port.init(r2i, 0), Port.init(ai, 2));
    net.link(Port.init(r3i, 0), Port.init(bi, 1));
    net.link(Port.init(r4i, 0), Port.init(bi, 2));

    net.print_net();

    const cut = net.find_cut(ai) orelse unreachable;
    std.debug.print("{}\n", .{cut});

    try net.reduce(cut.first, cut.second);

    net.print_net();
}
