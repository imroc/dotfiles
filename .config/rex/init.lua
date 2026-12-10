-- session
rex.unbind("cmd+k")
rex.unbind("cmd+shift+s")
rex.mode("session", { exclusive = true })
rex.bind("cmd+s", "client.mode.enter", { name = "session" })
rex.bind("session/r", "session.rename")
rex.bind("session/g", "session.switch")
rex.bind("session/enter", "client.mode.exit")
rex.bind("cmd+g", "session.switch")

-- navigation
rex.bind("cmd+h", "pane.focus.left")
rex.bind("cmd+l", "pane.focus.right")
rex.bind("cmd+k", "pane.focus.up")
rex.bind("cmd+j", "pane.focus.down")

-- zoom
rex.unbind("cmd+enter")
rex.unbind("cmd+shift+enter")
rex.bind("cmd+enter", "pane.zoom")

-- tab
rex.unbind("cmd+t")
rex.mode("tab", { exclusive = true })
rex.bind("cmd+t", "client.mode.enter", { name = "tab" })
rex.bind("tab/r", "client.tab.rename")
rex.bind("tab/n", "client.tab.new")
rex.bind("tab/x", "client.tab.close")
rex.bind("tab/shift+x", "client.tab.close_others")
rex.bind("tab/enter", "client.mode.exit")

-- sidebar
rex.unbind("cmd+/")
rex.bind("cmd+b", "client.sidebar.toggle")

-- quick terminal
-- rex.bind("cmd+/", "client.quick_terminal.toggle")

-- resize
rex.mode("resize", { exclusive = true })
rex.bind("cmd+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/l", "pane.resize", { direction = "right" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
-- Hold shift for bigger steps
rex.bind("resize/shift+h", "pane.resize", {
	direction = "left",
	amount = 15,
})
rex.bind("resize/shift+l", "pane.resize", {
	direction = "right",
	amount = 15,
})
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")

-- scroll
rex.mode("scroll", { exclusive = true })
rex.bind("cmd+u", "client.mode.enter", { name = "scroll" })
rex.bind("scroll/u", "client.scroll.page_up")
rex.bind("scroll/d", "client.scroll.page_down")
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })
rex.bind("scroll/g", "client.scroll.top")
rex.bind("scroll/shift+g", "client.scroll.bottom")
rex.bind("scroll/enter", "client.mode.exit")
