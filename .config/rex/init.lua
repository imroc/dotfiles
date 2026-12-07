-- session
rex.unbind("cmd+k")
rex.unbind("cmd+shift+s")
rex.bind("cmd+shift+s", "session.switch")
rex.bind("cmd+shift+r", "session.rename")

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
rex.bind("cmd+r", "client.tab.rename")

-- sidebar
rex.bind("cmd+b", "client.sidebar.toggle")

-- quick terminal
rex.bind("cmd+/", "client.quick_terminal.toggle")
