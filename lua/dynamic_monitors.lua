local utils = require("dynamic_monitors.utils")

--- @class dynamic_monitors.Config
--- @field profiles dynamic_monitors.Profile[]
--- @field notifications boolean

--- @class dynamic_monitors.Profile
--- @field name string
--- @field monitors dynamic_monitors.MonitorConfig[]
--- @field exclusive boolean?

--- @class dynamic_monitors.MonitorConfig
--- @field selector string
--- @field mode string
--- @field position string
--- @field scale number|string
--- @field transform integer?
--- @field disabled boolean?
--- @field optional boolean?
--- @field switches? string[]
--- @field devices? string[]

local M = {}
--- @type dynamic_monitors.Config
M.config = {
    profiles = {},
    notifications = true,
}
M.current_profile_name = nil

local function monitor_config_key(config_entry)
    return config_entry.selector
end

--- @param config_entry dynamic_monitors.MonitorConfig
local function resolve_monitor(config_entry)
    return hl.get_monitor(config_entry.selector)
end


---@param config_entry dynamic_monitors.MonitorConfig
local function apply_monitor_config(config_entry)
    local m = resolve_monitor(config_entry)

    if not m and config_entry.selector == "" then
        hl.monitor({
            output = "",
            mode = config_entry.mode,
            position = config_entry.position,
            scale = config_entry.scale,
        })
        return
    end
    if not m then return end

    local opts = {
        output = m.name,
        mode = config_entry.mode,
        position = config_entry.position,
        scale = config_entry.scale,
    }
    if config_entry.transform then opts.transform = config_entry.transform end
    if config_entry.disabled ~= nil then opts.disabled = config_entry.disabled end

    hl.monitor(opts)
end

local function profile_matches(profile)
    if #profile.monitors == 0 then return true end

    for _, mon in ipairs(profile.monitors) do
        if not mon.optional and not mon.disabled and mon.selector ~= "" then
            if not resolve_monitor(mon) then
                return false
            end
        end
    end
    return true
end

local function find_matching_profile()
    for _, profile in ipairs(M.config.profiles) do
        if profile_matches(profile) then
            return profile
        end
    end
    return nil
end

local function get_connected_monitor_names()
    local monitors = hl.get_monitors()
    local names = {}
    for _, m in ipairs(monitors) do
        names[m.name] = true
    end
    return names
end

local function count_enabled_monitors(except_name)
    local count = 0
    for _, m in ipairs(hl.get_monitors()) do
        if not m.disabled and m.name ~= except_name then
            count = count + 1
        end
    end
    return count
end

local function apply_profile(profile)
    if not profile then return end

    local configured = {}

    for _, mon in ipairs(profile.monitors) do
        apply_monitor_config(mon)
        local m = resolve_monitor(mon)
        if m then configured[m.name] = true end
    end

    if profile.exclusive then
        local names = get_connected_monitor_names()
        for name, _ in pairs(names) do
            if not configured[name] then
                hl.monitor({ output = name, disabled = true })
            end
        end
    end

    M.current_profile_name = profile.name

    if M.config.notifications then
        hl.notification.create({
            text = "Monitor Profile: " .. profile.name,
            duration = 3000,
        })
    end
end

function M.update()
    local profile = find_matching_profile()
    if profile then
        apply_profile(profile)
    else
        M.current_profile_name = nil
        if M.config.notifications then
            hl.notification.create({
                text = "No matching monitor profile found",
                duration = 3000,
            })
        end
    end
end

local function setup_switch_bindings()
    local switch_map = {}

    for _, profile in ipairs(M.config.profiles) do
        for _, mon in ipairs(profile.monitors) do
            if mon.switches then
                for _, switch_name in ipairs(mon.switches) do
                    if not switch_map[switch_name] then
                        switch_map[switch_name] = { monitors = {}, devices = {} }
                    end
                    switch_map[switch_name].monitors[monitor_config_key(mon)] = mon
                    if mon.devices then
                        for _, dev in ipairs(mon.devices) do
                            switch_map[switch_name].devices[dev] = true
                        end
                    end
                end
            end
        end
    end

    for switch_name, mapping in pairs(switch_map) do
        hl.bind("switch:on:" .. switch_name, function()
            for _, mon in pairs(mapping.monitors) do
                local m = resolve_monitor(mon)
                if m and count_enabled_monitors(m.name) > 0 then
                    hl.monitor({ output = m.name, disabled = true })
                end
            end
            for dev_name, _ in pairs(mapping.devices) do
                print("Disabling device: " .. dev_name)
                hl.device({ name = dev_name, enabled = false })
            end
        end)

        hl.bind("switch:off:" .. switch_name, function()
            hl.exec_cmd("hyprctl dispatch dpms on")

            for _, mon in pairs(mapping.monitors) do
                local m = resolve_monitor(mon)
                if m then
                    apply_monitor_config(mon)
                    hl.monitor({ output = m.name, disabled = false })
                end
            end
            for dev_name, _ in pairs(mapping.devices) do
                print("Enabling device: " .. dev_name)
                hl.device({ name = dev_name, enabled = true })
            end

            hl.exec_cmd("sh -c 'sleep 0.3; hyprctl dispatch dpms on'")
            M.update()
        end)
    end
end

function M.setup(user_config)
    M.config = utils.deep_extend({
        profiles = {},
        notifications = true,
    }, user_config or {})

    hl.on("config.reloaded", M.update)
    hl.on("hyprland.start", M.update)
    hl.on("monitor.added", M.update)
    hl.on("monitor.removed", M.update)

    setup_switch_bindings()

    M.update()
end

function M.get_current_profile()
    return M.current_profile_name
end

return M
