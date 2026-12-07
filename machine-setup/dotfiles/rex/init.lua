-- Rex keybindings, ported from the old Ghostty config.
-- List the actions you can bind with: rex -C <client> actions

-- Splits
rex.bind("cmd+d", "pane.split.right")
rex.bind("shift+cmd+d", "pane.split.down")
rex.bind("opt+cmd+left", "pane.focus.left")
rex.bind("opt+cmd+right", "pane.focus.right")
rex.bind("opt+cmd+up", "pane.focus.up")
rex.bind("opt+cmd+down", "pane.focus.down")
rex.bind("shift+cmd+z", "pane.zoom")
rex.bind("shift+cmd+=", "pane.balance")
