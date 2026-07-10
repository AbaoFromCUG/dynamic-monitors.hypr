# dynamic-monitors.hypr

A Lua plugin for [hipe](https://github.com/AbaoFromCUG/hipe) that automatically manages Hyprland monitor configurations based on connected displays and switch state (e.g., lid open/close). Inspired by [hyprdynamicmonitors](https://github.com/fiffeek/hyprdynamicmonitors).

## Structure

```
dynamic-monitors.hypr/
└── lua/
    ├── dynamic_monitors.lua       # Entry point: setup() + public API
    └── dynamic_monitors/
        └── utils.lua               # Utility functions
```

## Usage

```lua
require("hipe").setup({
    spec = {
        {
            "AbaoFromCUG/dynamic-monitors.hypr",
            opts = {
                notifications = true,
                profiles = {
                    {
                        name = "Docked",
                        monitors = {
                            {
                                selector = "desc:Dell Inc. DELL ...",
                                mode = "2560x1440@59.95",
                                position = "0x0",
                                scale = 1,
                                transform = 1,
                            },
                            {
                                selector = "desc:Your laptop monitor ...",
                                mode = "...",
                                position = "...",
                                scale = 1,
                                switches = { "Lid Switch" },
                                devices = { "my-keyboard-name", "my-touchpad-name" },
                            },
                        },
                    },
                    {
                        name = "Fallback",
                        monitors = {
                            {
                                selector = "",
                                mode = "preferred",
                                position = "auto",
                                scale = "auto",
                            },
                        },
                    },
                },
            },
        },
    },
})
```

## Profile Matching

Profiles are evaluated in order. The first profile where all **required** (non-optional) monitors are connected is applied. A profile with an empty `monitors` list always matches (fallback).

## Monitor Config Fields

| Field | Type | Required | Description |
|---|---|---|---|---|
| `selector` | `string` | yes | Monitor description passed to `hl.get_monitor()`, or `""` for auto-detect |
| `mode` | `string` | yes | Resolution and refresh rate, e.g. `"2560x1440@60"`, `"preferred"` |
| `position` | `string` | yes | Position in `"WxH"` format, `"auto"`, or `"0x0"` |
| `scale` | `number` \| `string` | yes | Scale factor, e.g. `1`, `2`, or `"auto"` |
| `transform` | `integer` | no | Transform/rotation (`0` = normal, `1` = 90° clockwise) |
| `disabled` | `boolean` | no | Explicitly enable/disable this monitor |
| `optional` | `boolean` | no | If true, this monitor is not required for profile matching |
| `switches` | `string[]` | no | Switch names (from `hyprctl switches`) that control this monitor. On switch-on, the monitor and its devices are disabled; on switch-off, re-enabled. |
| `devices` | `string[]` | no | Device names (from `hyprctl devices`) to enable/disable along with this monitor via its switches. |

## Profile Fields

| Field | Type | Description |
|---|---|---|
| `name` | `string` | Profile name (shown in notifications) |
| `monitors` | `MonitorConfig[]` | List of monitor configurations |
| `exclusive` | `boolean?` | If true, monitors not in this profile are disabled |

## API

### `setup(user_config)`

Initialize the plugin with an optional config table. Registers event handlers for `config.reloaded`, `hyprland.start`, `monitor.added`, `monitor.removed`, and switch bindings (from `switches` fields in monitor configs).

### `update()`

Manually trigger profile matching and application.

### `get_current_profile()`

Returns the name of the currently active profile, or `nil`.
